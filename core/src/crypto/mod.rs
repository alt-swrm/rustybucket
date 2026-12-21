//! Key derivation, key wrapping and recovery codes.
//!
//! The database key (DEK) is random. Each unlock method ("slot") derives or
//! holds a key-encryption key (KEK) that wraps the DEK with XChaCha20-Poly1305.

use argon2::{Algorithm, Argon2, Params, Version};
use chacha20poly1305::aead::{Aead, KeyInit, Payload};
use chacha20poly1305::{XChaCha20Poly1305, XNonce};
use serde::{Deserialize, Serialize};
use zeroize::Zeroizing;

use crate::error::{CoreError, CoreResult};

pub const KEY_LEN: usize = 32;
pub const SALT_LEN: usize = 16;
pub const NONCE_LEN: usize = 24;

/// 256-bit secret key, wiped from memory on drop.
#[derive(Clone)]
pub struct SecretKey(Zeroizing<[u8; KEY_LEN]>);

impl SecretKey {
    pub fn generate() -> Self {
        let mut k = Zeroizing::new([0u8; KEY_LEN]);
        rand::fill(&mut k[..]);
        Self(k)
    }

    pub fn from_slice(bytes: &[u8]) -> CoreResult<Self> {
        let arr: [u8; KEY_LEN] = bytes.try_into().map_err(|_| CoreError::CorruptKeyFile)?;
        Ok(Self(Zeroizing::new(arr)))
    }

    pub fn expose(&self) -> &[u8; KEY_LEN] {
        &self.0
    }
}

pub fn random_bytes<const N: usize>() -> [u8; N] {
    let mut b = [0u8; N];
    rand::fill(&mut b[..]);
    b
}

/// Argon2id cost parameters; stored per slot so they can be raised later.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
pub struct KdfParams {
    pub m_cost_kib: u32,
    pub t_cost: u32,
    pub p_cost: u32,
}

impl KdfParams {
    /// ~0.3–1 s on a mid-range phone.
    pub const DEFAULT: Self = Self { m_cost_kib: 64 * 1024, t_cost: 3, p_cost: 1 };

    #[cfg(test)]
    pub const TEST: Self = Self { m_cost_kib: 64, t_cost: 1, p_cost: 1 };
}

pub fn derive_key(secret: &[u8], salt: &[u8], p: KdfParams) -> CoreResult<SecretKey> {
    let params = Params::new(p.m_cost_kib, p.t_cost, p.p_cost, Some(KEY_LEN))
        .map_err(|_| CoreError::CorruptKeyFile)?;
    let mut out = Zeroizing::new([0u8; KEY_LEN]);
    Argon2::new(Algorithm::Argon2id, Version::V0x13, params)
        .hash_password_into(secret, salt, &mut out[..])
        .map_err(|_| CoreError::CorruptKeyFile)?;
    Ok(SecretKey(out))
}

/// Encrypts `key` under `kek`. `aad` binds the result to its context
/// (vault id + slot kind) so blobs cannot be swapped between slots.
pub fn wrap(kek: &SecretKey, key: &SecretKey, aad: &[u8]) -> ([u8; NONCE_LEN], Vec<u8>) {
    let nonce = random_bytes::<NONCE_LEN>();
    let ct = cipher(kek)
        .encrypt(&XNonce::from(nonce), Payload { msg: key.expose(), aad })
        .expect("XChaCha20-Poly1305 encryption cannot fail for small inputs");
    (nonce, ct)
}

/// Fails with [`CoreError::WrongCredentials`] if the KEK is wrong or the blob was tampered with.
pub fn unwrap(kek: &SecretKey, nonce: &[u8], ct: &[u8], aad: &[u8]) -> CoreResult<SecretKey> {
    let nonce: [u8; NONCE_LEN] = nonce.try_into().map_err(|_| CoreError::CorruptKeyFile)?;
    let pt = Zeroizing::new(
        cipher(kek)
            .decrypt(&XNonce::from(nonce), Payload { msg: ct, aad })
            .map_err(|_| CoreError::WrongCredentials)?,
    );
    SecretKey::from_slice(&pt)
}

fn cipher(kek: &SecretKey) -> XChaCha20Poly1305 {
    XChaCha20Poly1305::new_from_slice(kek.expose()).expect("key length is fixed")
}

/// Recovery codes: 25 Crockford base32 symbols (125 bits), shown as
/// `XXXXX-XXXXX-XXXXX-XXXXX-XXXXX`.
pub mod recovery {
    use zeroize::Zeroizing;

    const ALPHABET: &[u8; 32] = b"0123456789ABCDEFGHJKMNPQRSTVWXYZ";
    pub const SYMBOLS: usize = 25;
    const GROUP: usize = 5;

    pub fn generate() -> Zeroizing<String> {
        let raw = Zeroizing::new(super::random_bytes::<SYMBOLS>());
        let mut s = Zeroizing::new(String::with_capacity(SYMBOLS + SYMBOLS / GROUP));
        for (i, b) in raw.iter().enumerate() {
            if i > 0 && i % GROUP == 0 {
                s.push('-');
            }
            s.push(ALPHABET[(b & 31) as usize] as char);
        }
        s
    }

    /// Canonical form used as KDF input: uppercase, separators removed,
    /// Crockford look-alikes mapped (O→0, I/L→1). `None` if malformed.
    pub fn normalize(input: &str) -> Option<Zeroizing<String>> {
        let mut out = Zeroizing::new(String::with_capacity(SYMBOLS));
        for c in input.chars() {
            let c = match c.to_ascii_uppercase() {
                '-' | ' ' => continue,
                'O' => '0',
                'I' | 'L' => '1',
                c => c,
            };
            if !c.is_ascii() || !ALPHABET.contains(&(c as u8)) {
                return None;
            }
            out.push(c);
        }
        (out.len() == SYMBOLS).then_some(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn wrap_unwrap_and_tamper() {
        let kek = derive_key(b"123456", &[7; SALT_LEN], KdfParams::TEST).unwrap();
        let dek = SecretKey::generate();
        let (nonce, ct) = wrap(&kek, &dek, b"ctx");
        assert_eq!(unwrap(&kek, &nonce, &ct, b"ctx").unwrap().expose(), dek.expose());

        let other = derive_key(b"654321", &[7; SALT_LEN], KdfParams::TEST).unwrap();
        assert!(matches!(unwrap(&other, &nonce, &ct, b"ctx"), Err(CoreError::WrongCredentials)));
        assert!(matches!(unwrap(&kek, &nonce, &ct, b"other"), Err(CoreError::WrongCredentials)));
    }

    #[test]
    fn kdf_is_deterministic_and_salted() {
        let a = derive_key(b"pw", &[1; SALT_LEN], KdfParams::TEST).unwrap();
        let b = derive_key(b"pw", &[1; SALT_LEN], KdfParams::TEST).unwrap();
        let c = derive_key(b"pw", &[2; SALT_LEN], KdfParams::TEST).unwrap();
        assert_eq!(a.expose(), b.expose());
        assert_ne!(a.expose(), c.expose());
    }

    #[test]
    fn recovery_code_format_and_normalize() {
        let code = recovery::generate();
        assert_eq!(code.len(), 29);
        assert_eq!(code.matches('-').count(), 4);
        let n = recovery::normalize(&code).unwrap();
        assert_eq!(n.len(), recovery::SYMBOLS);
        // Lowercase, spaces and look-alikes are accepted.
        let sloppy = code.to_lowercase().replace('-', " ").replace('0', "o").replace('1', "l");
        assert_eq!(*recovery::normalize(&sloppy).unwrap(), *n);
        assert!(recovery::normalize("ABC").is_none());
        assert!(recovery::normalize(&format!("{}U", &n[..24])).is_none()); // U not in alphabet
    }
}
