//! `keys.json`: the only unencrypted file. Holds the DEK wrapped once per
//! unlock method, plus KDF parameters and the failed-attempt counter.

use std::fs;
use std::io::Write;
use std::path::Path;

use base64::Engine;
use base64::engine::general_purpose::STANDARD as B64;
use serde::{Deserialize, Serialize};

use crate::crypto::{self, KdfParams, SALT_LEN, SecretKey};
use crate::error::{CoreError, CoreResult};
use super::SecretKind;

pub const FORMAT_VERSION: u32 = 1;

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SlotKind {
    /// KEK = Argon2id(PIN or password).
    Secret,
    /// KEK = Argon2id(normalized recovery code).
    Recovery,
    /// KEK is random and held by the platform keystore behind biometrics.
    Biometric,
}

impl SlotKind {
    fn as_str(self) -> &'static str {
        match self {
            SlotKind::Secret => "secret",
            SlotKind::Recovery => "recovery",
            SlotKind::Biometric => "biometric",
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Slot {
    pub kind: SlotKind,
    /// Present for KDF-derived slots, absent for `Biometric`.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub kdf: Option<KdfParams>,
    #[serde(default, with = "b64_opt", skip_serializing_if = "Option::is_none")]
    pub salt: Option<Vec<u8>>,
    #[serde(with = "b64")]
    pub nonce: Vec<u8>,
    #[serde(with = "b64")]
    pub ciphertext: Vec<u8>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct KeyFile {
    pub version: u32,
    #[serde(with = "b64")]
    pub vault_id: Vec<u8>,
    pub secret_kind: SecretKind,
    pub slots: Vec<Slot>,
    #[serde(default)]
    pub failed_attempts: u32,
    #[serde(default)]
    pub last_failed_at: u64,
}

impl KeyFile {
    pub fn new(secret_kind: SecretKind) -> Self {
        Self {
            version: FORMAT_VERSION,
            vault_id: crypto::random_bytes::<16>().to_vec(),
            secret_kind,
            slots: Vec::new(),
            failed_attempts: 0,
            last_failed_at: 0,
        }
    }

    pub fn load(path: &Path) -> CoreResult<Self> {
        let bytes = fs::read(path)?;
        let kf: KeyFile = serde_json::from_slice(&bytes).map_err(|_| CoreError::CorruptKeyFile)?;
        if kf.version != FORMAT_VERSION {
            return Err(CoreError::CorruptKeyFile);
        }
        Ok(kf)
    }

    /// Atomic replace: write temp file, fsync, rename over the original.
    pub fn save(&self, path: &Path) -> CoreResult<()> {
        let tmp = path.with_extension("json.tmp");
        {
            let mut f = fs::File::create(&tmp)?;
            f.write_all(&serde_json::to_vec_pretty(self).expect("serializable"))?;
            f.sync_all()?;
        }
        fs::rename(&tmp, path)?;
        if let Some(dir) = path.parent() {
            // Persist the rename itself; not supported everywhere, so best effort.
            let _ = fs::File::open(dir).and_then(|d| d.sync_all());
        }
        Ok(())
    }

    pub fn slot(&self, kind: SlotKind) -> Option<&Slot> {
        self.slots.iter().find(|s| s.kind == kind)
    }

    pub fn has_slot(&self, kind: SlotKind) -> bool {
        self.slot(kind).is_some()
    }

    pub fn remove_slot(&mut self, kind: SlotKind) {
        self.slots.retain(|s| s.kind != kind);
    }

    fn aad(&self, kind: SlotKind) -> Vec<u8> {
        let mut aad = b"rustybucket/keyslot/v1/".to_vec();
        aad.extend_from_slice(&self.vault_id);
        aad.push(b'/');
        aad.extend_from_slice(kind.as_str().as_bytes());
        aad
    }

    /// Adds or replaces a slot whose KEK is derived from `secret`.
    pub fn set_derived_slot(&mut self, kind: SlotKind, secret: &[u8], dek: &SecretKey, kdf: KdfParams)
        -> CoreResult<()> {
        let salt = crypto::random_bytes::<SALT_LEN>();
        let kek = crypto::derive_key(secret, &salt, kdf)?;
        let (nonce, ciphertext) = crypto::wrap(&kek, dek, &self.aad(kind));
        self.remove_slot(kind);
        self.slots.push(Slot {
            kind,
            kdf: Some(kdf),
            salt: Some(salt.to_vec()),
            nonce: nonce.to_vec(),
            ciphertext,
        });
        Ok(())
    }

    /// Adds or replaces a slot wrapped directly by `kek`.
    pub fn set_raw_slot(&mut self, kind: SlotKind, kek: &SecretKey, dek: &SecretKey) {
        let (nonce, ciphertext) = crypto::wrap(kek, dek, &self.aad(kind));
        self.remove_slot(kind);
        self.slots.push(Slot { kind, kdf: None, salt: None, nonce: nonce.to_vec(), ciphertext });
    }

    pub fn open_derived_slot(&self, kind: SlotKind, secret: &[u8]) -> CoreResult<SecretKey> {
        let slot = self.slot(kind).ok_or(CoreError::WrongCredentials)?;
        let (Some(kdf), Some(salt)) = (slot.kdf, slot.salt.as_deref()) else {
            return Err(CoreError::CorruptKeyFile);
        };
        let kek = crypto::derive_key(secret, salt, kdf)?;
        crypto::unwrap(&kek, &slot.nonce, &slot.ciphertext, &self.aad(kind))
    }

    pub fn open_raw_slot(&self, kind: SlotKind, kek: &SecretKey) -> CoreResult<SecretKey> {
        let slot = self.slot(kind).ok_or(CoreError::WrongCredentials)?;
        crypto::unwrap(kek, &slot.nonce, &slot.ciphertext, &self.aad(kind))
    }
}

mod b64 {
    use super::*;
    use serde::{Deserializer, Serializer};

    pub fn serialize<S: Serializer>(v: &[u8], s: S) -> Result<S::Ok, S::Error> {
        s.serialize_str(&B64.encode(v))
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Vec<u8>, D::Error> {
        let s = String::deserialize(d)?;
        B64.decode(s).map_err(serde::de::Error::custom)
    }
}

mod b64_opt {
    use super::*;
    use serde::{Deserializer, Serializer};

    pub fn serialize<S: Serializer>(v: &Option<Vec<u8>>, s: S) -> Result<S::Ok, S::Error> {
        match v {
            Some(v) => b64::serialize(v, s),
            None => s.serialize_none(),
        }
    }

    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Option<Vec<u8>>, D::Error> {
        Option::<String>::deserialize(d)?
            .map(|s| B64.decode(s).map_err(serde::de::Error::custom))
            .transpose()
    }
}
