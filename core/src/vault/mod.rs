//! The vault: an encrypted database plus the key file that unlocks it.
//! Key hierarchy as in RustyCoin: a random DEK wrapped once per unlock method.

mod keyfile;

use std::fs;
use std::path::{Path, PathBuf};

use rusqlite::Connection;
use serde::{Deserialize, Serialize};
use zeroize::Zeroizing;

pub use keyfile::SlotKind;
use keyfile::KeyFile;

use crate::crypto::{KdfParams, SecretKey, recovery};
use crate::error::{CoreError, CoreResult};
use crate::storage;

const KEY_FILE: &str = "keys.json";
const DB_FILE: &str = "rustybucket.db";

/// Wrong attempts allowed before cooldowns start.
const FREE_ATTEMPTS: u32 = 5;
const BASE_COOLDOWN_SECS: u64 = 30;
const MAX_COOLDOWN_SECS: u64 = 3600;

pub const MIN_PIN_LEN: usize = 6;
pub const MIN_PASSWORD_LEN: usize = 8;

/// Whether the user unlocks with a numeric PIN or a free-form password.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SecretKind {
    Pin,
    Password,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum VaultStatus {
    NotCreated,
    Locked { secret_kind: SecretKind, biometric_enabled: bool },
}

pub enum Credential<'a> {
    Secret(&'a str),
    RecoveryCode(&'a str),
    BiometricKey(&'a SecretKey),
}

pub struct Vault {
    dir: PathBuf,
    keys: KeyFile,
    dek: SecretKey,
    conn: Connection,
    kdf: KdfParams,
}

impl Vault {
    pub fn status(dir: &Path) -> CoreResult<VaultStatus> {
        let path = dir.join(KEY_FILE);
        if !path.exists() {
            return Ok(VaultStatus::NotCreated);
        }
        let kf = KeyFile::load(&path)?;
        Ok(VaultStatus::Locked {
            secret_kind: kf.secret_kind,
            biometric_enabled: kf.has_slot(SlotKind::Biometric),
        })
    }

    /// Creates a new vault. Returns it unlocked, with the recovery code to show the user once.
    pub fn create(dir: &Path, secret: &str, kind: SecretKind) -> CoreResult<(Self, Zeroizing<String>)> {
        Self::create_with(dir, secret, kind, KdfParams::DEFAULT)
    }

    fn create_with(dir: &Path, secret: &str, kind: SecretKind, kdf: KdfParams)
        -> CoreResult<(Self, Zeroizing<String>)> {
        validate_secret(secret, kind)?;
        fs::create_dir_all(dir)?;
        if dir.join(KEY_FILE).exists() {
            return Err(CoreError::VaultAlreadyExists);
        }
        // A DB without a key file is a leftover from an interrupted create: unusable, discard.
        remove_db_files(dir)?;

        let dek = SecretKey::generate();
        let conn = storage::open(&dir.join(DB_FILE), &dek)?;

        let code = recovery::generate();
        let mut keys = KeyFile::new(kind);
        keys.set_derived_slot(SlotKind::Secret, secret.as_bytes(), &dek, kdf)?;
        let norm = recovery::normalize(&code).expect("generated code is valid");
        keys.set_derived_slot(SlotKind::Recovery, norm.as_bytes(), &dek, kdf)?;
        // Written last: its presence marks the vault as created.
        keys.save(&dir.join(KEY_FILE))?;

        Ok((Self { dir: dir.to_path_buf(), keys, dek, conn, kdf }, code))
    }

    pub fn unlock(dir: &Path, cred: Credential) -> CoreResult<Self> {
        Self::unlock_at(dir, cred, crate::clock::now_secs())
    }

    fn unlock_at(dir: &Path, cred: Credential, now: u64) -> CoreResult<Self> {
        let key_path = dir.join(KEY_FILE);
        if !key_path.exists() {
            return Err(CoreError::VaultNotFound);
        }
        let mut keys = KeyFile::load(&key_path)?;

        if let Some(wait) = cooldown_remaining(&keys, now) {
            return Err(CoreError::TooManyAttempts { retry_after_secs: wait });
        }

        let result = match cred {
            Credential::Secret(s) => keys.open_derived_slot(SlotKind::Secret, s.as_bytes()),
            Credential::RecoveryCode(c) => match recovery::normalize(c) {
                Some(n) => keys.open_derived_slot(SlotKind::Recovery, n.as_bytes()),
                None => Err(CoreError::WrongCredentials),
            },
            Credential::BiometricKey(k) => keys.open_raw_slot(SlotKind::Biometric, k),
        };

        let dek = match result {
            Ok(dek) => dek,
            Err(CoreError::WrongCredentials) => {
                keys.failed_attempts += 1;
                keys.last_failed_at = now;
                keys.save(&key_path)?;
                return Err(match cooldown_remaining(&keys, now) {
                    Some(wait) => CoreError::TooManyAttempts { retry_after_secs: wait },
                    None => CoreError::WrongCredentials,
                });
            }
            Err(e) => return Err(e),
        };

        if keys.failed_attempts > 0 {
            keys.failed_attempts = 0;
            keys.last_failed_at = 0;
            keys.save(&key_path)?;
        }

        let conn = storage::open(&dir.join(DB_FILE), &dek)?;
        let kdf = keys.slot(SlotKind::Secret).and_then(|s| s.kdf).unwrap_or(KdfParams::DEFAULT);
        Ok(Self { dir: dir.to_path_buf(), keys, dek, conn, kdf })
    }

    pub fn dir(&self) -> &Path {
        &self.dir
    }

    pub fn conn(&self) -> &Connection {
        &self.conn
    }

    pub fn conn_mut(&mut self) -> &mut Connection {
        &mut self.conn
    }

    pub fn secret_kind(&self) -> SecretKind {
        self.keys.secret_kind
    }

    /// Replaces the PIN/password. Only re-wraps the DEK; the database is untouched.
    pub fn change_secret(&mut self, new_secret: &str, kind: SecretKind) -> CoreResult<()> {
        validate_secret(new_secret, kind)?;
        let mut keys = self.keys.clone();
        keys.secret_kind = kind;
        keys.set_derived_slot(SlotKind::Secret, new_secret.as_bytes(), &self.dek, self.kdf)?;
        self.commit_keys(keys)
    }

    /// Invalidates the old recovery code and returns a new one.
    pub fn regenerate_recovery_code(&mut self) -> CoreResult<Zeroizing<String>> {
        let code = recovery::generate();
        let norm = recovery::normalize(&code).expect("generated code is valid");
        let mut keys = self.keys.clone();
        keys.set_derived_slot(SlotKind::Recovery, norm.as_bytes(), &self.dek, self.kdf)?;
        self.commit_keys(keys)?;
        Ok(code)
    }

    /// Creates a biometric slot. The returned KEK must be handed to the platform
    /// keystore (biometric-bound) and is needed for every biometric unlock.
    pub fn enable_biometric(&mut self) -> CoreResult<SecretKey> {
        let kek = SecretKey::generate();
        let mut keys = self.keys.clone();
        keys.set_raw_slot(SlotKind::Biometric, &kek, &self.dek);
        self.commit_keys(keys)?;
        Ok(kek)
    }

    pub fn disable_biometric(&mut self) -> CoreResult<()> {
        let mut keys = self.keys.clone();
        keys.remove_slot(SlotKind::Biometric);
        self.commit_keys(keys)
    }

    pub fn biometric_enabled(&self) -> bool {
        self.keys.has_slot(SlotKind::Biometric)
    }

    /// Persist first, then update memory, so a failed write leaves both consistent.
    fn commit_keys(&mut self, keys: KeyFile) -> CoreResult<()> {
        keys.save(&self.dir.join(KEY_FILE))?;
        self.keys = keys;
        Ok(())
    }
}

fn validate_secret(secret: &str, kind: SecretKind) -> CoreResult<()> {
    let ok = match kind {
        SecretKind::Pin => {
            secret.len() >= MIN_PIN_LEN && secret.bytes().all(|b| b.is_ascii_digit())
        }
        SecretKind::Password => secret.chars().count() >= MIN_PASSWORD_LEN,
    };
    if ok { Ok(()) } else { Err(CoreError::WeakSecret) }
}

fn cooldown_remaining(keys: &KeyFile, now: u64) -> Option<u64> {
    let over = keys.failed_attempts.checked_sub(FREE_ATTEMPTS)?;
    let cooldown = BASE_COOLDOWN_SECS
        .saturating_mul(1u64 << over.min(16))
        .min(MAX_COOLDOWN_SECS);
    let until = keys.last_failed_at.saturating_add(cooldown);
    (now < until).then(|| until - now)
}

fn remove_db_files(dir: &Path) -> CoreResult<()> {
    for suffix in ["", "-wal", "-shm", "-journal"] {
        let p = dir.join(format!("{DB_FILE}{suffix}"));
        if p.exists() {
            fs::remove_file(p)?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    const PIN: &str = "135790";
    const T0: u64 = 1_760_000_000;

    fn create(dir: &Path) -> (Vault, Zeroizing<String>) {
        Vault::create_with(dir, PIN, SecretKind::Pin, KdfParams::TEST).unwrap()
    }

    fn put(v: &Vault, val: &str) {
        v.conn().execute("INSERT OR REPLACE INTO setting(key, value) VALUES ('k', ?1)", [val]).unwrap();
    }

    fn get(v: &Vault) -> String {
        v.conn().query_row("SELECT value FROM setting WHERE key = 'k'", [], |r| r.get(0)).unwrap()
    }

    #[test]
    fn create_lock_unlock() {
        let dir = tempfile::tempdir().unwrap();
        assert_eq!(Vault::status(dir.path()).unwrap(), VaultStatus::NotCreated);

        let (v, code) = create(dir.path());
        put(&v, "data");
        drop(v);

        assert_eq!(
            Vault::status(dir.path()).unwrap(),
            VaultStatus::Locked { secret_kind: SecretKind::Pin, biometric_enabled: false }
        );
        let v = Vault::unlock(dir.path(), Credential::Secret(PIN)).unwrap();
        assert_eq!(get(&v), "data");
        drop(v);

        let v = Vault::unlock(dir.path(), Credential::RecoveryCode(&code.to_lowercase())).unwrap();
        assert_eq!(get(&v), "data");

        assert!(matches!(
            Vault::create_with(dir.path(), PIN, SecretKind::Pin, KdfParams::TEST),
            Err(CoreError::VaultAlreadyExists)
        ));
    }

    #[test]
    fn key_file_holds_no_plaintext_key() {
        let dir = tempfile::tempdir().unwrap();
        let (v, _) = create(dir.path());
        let json = fs::read_to_string(dir.path().join(KEY_FILE)).unwrap();
        let dek_b64 = base64::Engine::encode(&base64::engine::general_purpose::STANDARD, v.dek.expose());
        assert!(!json.contains(&dek_b64));
        assert!(!json.contains(PIN));
    }

    #[test]
    fn weak_secrets_rejected() {
        let dir = tempfile::tempdir().unwrap();
        for (s, k) in [("12345", SecretKind::Pin), ("12a456", SecretKind::Pin), ("short", SecretKind::Password)] {
            assert!(matches!(
                Vault::create_with(dir.path(), s, k, KdfParams::TEST),
                Err(CoreError::WeakSecret)
            ));
        }
        // Non-ASCII passwords count characters, not bytes.
        assert!(Vault::create_with(dir.path(), "пароль12", SecretKind::Password, KdfParams::TEST).is_ok());
    }

    #[test]
    fn change_secret_and_regenerate_recovery() {
        let dir = tempfile::tempdir().unwrap();
        let (mut v, old_code) = create(dir.path());
        put(&v, "data");
        v.change_secret("correct horse", SecretKind::Password).unwrap();
        let new_code = v.regenerate_recovery_code().unwrap();
        drop(v);

        assert!(matches!(Vault::unlock(dir.path(), Credential::Secret(PIN)), Err(CoreError::WrongCredentials)));
        assert!(matches!(
            Vault::unlock(dir.path(), Credential::RecoveryCode(&old_code)),
            Err(CoreError::WrongCredentials)
        ));
        assert_eq!(get(&Vault::unlock(dir.path(), Credential::Secret("correct horse")).unwrap()), "data");
        assert_eq!(get(&Vault::unlock(dir.path(), Credential::RecoveryCode(&new_code)).unwrap()), "data");
        assert!(matches!(
            Vault::status(dir.path()).unwrap(),
            VaultStatus::Locked { secret_kind: SecretKind::Password, .. }
        ));
    }

    #[test]
    fn biometric_slot() {
        let dir = tempfile::tempdir().unwrap();
        let (mut v, _) = create(dir.path());
        let kek = v.enable_biometric().unwrap();
        drop(v);

        assert!(matches!(
            Vault::status(dir.path()).unwrap(),
            VaultStatus::Locked { biometric_enabled: true, .. }
        ));
        let mut v = Vault::unlock(dir.path(), Credential::BiometricKey(&kek)).unwrap();
        assert!(matches!(
            Vault::unlock(dir.path(), Credential::BiometricKey(&SecretKey::generate())),
            Err(CoreError::WrongCredentials)
        ));
        v.disable_biometric().unwrap();
        drop(v);
        assert!(matches!(
            Vault::unlock(dir.path(), Credential::BiometricKey(&kek)),
            Err(CoreError::WrongCredentials)
        ));
    }

    #[test]
    fn cooldown_after_repeated_failures() {
        let dir = tempfile::tempdir().unwrap();
        drop(create(dir.path()));
        let wrong = || Vault::unlock_at(dir.path(), Credential::Secret("000000"), T0);

        for _ in 0..FREE_ATTEMPTS - 1 {
            assert!(matches!(wrong(), Err(CoreError::WrongCredentials)));
        }
        // The 5th failure starts the first cooldown.
        assert!(matches!(wrong(), Err(CoreError::TooManyAttempts { retry_after_secs: 30 })));
        // Even the right PIN is refused during the cooldown.
        assert!(matches!(
            Vault::unlock_at(dir.path(), Credential::Secret(PIN), T0 + 10),
            Err(CoreError::TooManyAttempts { retry_after_secs: 20 })
        ));
        // After it expires, another failure doubles the wait.
        assert!(matches!(
            Vault::unlock_at(dir.path(), Credential::Secret("000000"), T0 + 30),
            Err(CoreError::TooManyAttempts { retry_after_secs: 60 })
        ));
        // Success resets the counter.
        Vault::unlock_at(dir.path(), Credential::Secret(PIN), T0 + 90).unwrap();
        assert!(matches!(
            Vault::unlock_at(dir.path(), Credential::Secret("000000"), T0 + 91),
            Err(CoreError::WrongCredentials)
        ));
    }

    #[test]
    fn interrupted_create_is_recovered() {
        let dir = tempfile::tempdir().unwrap();
        fs::write(dir.path().join(DB_FILE), b"garbage from a crashed create").unwrap();
        assert_eq!(Vault::status(dir.path()).unwrap(), VaultStatus::NotCreated);
        create(dir.path());
    }
}
