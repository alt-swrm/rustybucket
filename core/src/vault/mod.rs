//! The vault: an encrypted database plus the key file that unlocks it. The
//! logic is shared with RustyCoin (rustykit); this module says how
//! RustyBucket's database is opened.

use std::path::Path;

use rusqlite::Connection;

use crate::crypto::SecretKey;
use crate::error::CoreError;
use crate::storage;

pub use rustykit::vault::Credential;
use rustykit::vault as kit;

// The UI-facing types are RustyBucket's own (the Dart bindings are generated
// for this crate), converted to and from rustykit's at the API.

/// Whether the user unlocks with a numeric PIN or a free-form password.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum SecretKind {
    Pin,
    Password,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum VaultStatus {
    NotCreated,
    Locked { secret_kind: SecretKind, biometric_enabled: bool },
}

/// Why the vault is gone: another device removed this one from sync and asked
/// it to erase its data.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ErasedNotice {
    /// The name of the device that asked.
    pub by: String,
    /// Unix ms.
    pub at: i64,
}

impl From<kit::ErasedNotice> for ErasedNotice {
    fn from(n: kit::ErasedNotice) -> Self {
        ErasedNotice { by: n.by, at: n.at }
    }
}

impl From<ErasedNotice> for kit::ErasedNotice {
    fn from(n: ErasedNotice) -> Self {
        kit::ErasedNotice { by: n.by, at: n.at }
    }
}

impl From<SecretKind> for kit::SecretKind {
    fn from(k: SecretKind) -> Self {
        match k {
            SecretKind::Pin => kit::SecretKind::Pin,
            SecretKind::Password => kit::SecretKind::Password,
        }
    }
}

impl From<kit::SecretKind> for SecretKind {
    fn from(k: kit::SecretKind) -> Self {
        match k {
            kit::SecretKind::Pin => SecretKind::Pin,
            kit::SecretKind::Password => SecretKind::Password,
        }
    }
}

impl From<kit::VaultStatus> for VaultStatus {
    fn from(s: kit::VaultStatus) -> Self {
        match s {
            kit::VaultStatus::NotCreated => VaultStatus::NotCreated,
            kit::VaultStatus::Locked { secret_kind, biometric_enabled } => {
                VaultStatus::Locked { secret_kind: secret_kind.into(), biometric_enabled }
            }
        }
    }
}

pub struct RustyBucketVault;

impl kit::VaultSpec for RustyBucketVault {
    type Error = CoreError;
    const PROFILE: &'static rustykit::profile::Profile = &crate::profile::PROFILE;
    const DB_FILE: &'static str = "rustybucket.db";

    fn open_db(path: &Path, key: &SecretKey) -> Result<Connection, CoreError> {
        storage::open(path, key)
    }
}

pub type Vault = kit::Vault<RustyBucketVault>;

#[cfg(test)]
mod tests {
    use std::fs;

    use super::*;
    use crate::crypto::KdfParams;

    const PIN: &str = "135790";

    #[test]
    fn create_lock_unlock_with_the_real_schema() {
        let dir = tempfile::tempdir().unwrap();
        let (v, code) = Vault::create_with(dir.path(), PIN, kit::SecretKind::Pin, KdfParams::TEST).unwrap();
        v.conn().execute("INSERT INTO setting(key, value, updated_at) VALUES ('k', 'data', 1)", []).unwrap();
        drop(v);
        assert!(dir.path().join("rustybucket.db").exists());
        let get = |v: &Vault| -> String { v.conn().query_row("SELECT value FROM setting WHERE key = 'k'", [], |r| r.get(0)).unwrap() };
        assert_eq!(get(&Vault::unlock(dir.path(), Credential::Secret(PIN)).unwrap()), "data");
        assert_eq!(get(&Vault::unlock(dir.path(), Credential::RecoveryCode(&code)).unwrap()), "data");
        assert!(matches!(Vault::unlock(dir.path(), Credential::Secret("000000")), Err(CoreError::WrongCredentials)));
    }

    /// A vault created before the core moved to rustykit
    /// (tests/fixtures/pre_rustykit) still opens with PIN and recovery code.
    #[test]
    fn opens_a_vault_created_before_rustykit() {
        let fx = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/pre_rustykit");
        let tmp = tempfile::tempdir().unwrap();
        for f in ["keys.json", "rustybucket.db"] {
            fs::copy(fx.join("vault").join(f), tmp.path().join(f)).unwrap();
        }
        let read = |v: &Vault| -> String {
            v.conn().query_row("SELECT value FROM setting WHERE key = 'compat'", [], |r| r.get(0)).unwrap()
        };
        assert_eq!(read(&Vault::unlock(tmp.path(), Credential::Secret(PIN)).unwrap()), "pre-rustykit");
        let code = fs::read_to_string(fx.join("recovery.txt")).unwrap();
        assert_eq!(read(&Vault::unlock(tmp.path(), Credential::RecoveryCode(&code)).unwrap()), "pre-rustykit");
    }
}
