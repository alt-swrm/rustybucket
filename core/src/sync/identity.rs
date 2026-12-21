//! This device's sync identity: a random id plus two key pairs.
//! X25519 lets other devices seal a rotated sync key to this device; Ed25519
//! signs the key rotations it authors. Private keys never leave `sync_state`.

use ed25519_dalek::SigningKey;
use rusqlite::{Connection, OptionalExtension, params};
use uuid::Uuid;
use x25519_dalek::{PublicKey, StaticSecret};
use zeroize::Zeroizing;

use crate::crypto;
use crate::domain::{clean_name, new_id};
use crate::error::CoreResult;

/// The public part, safe to publish in the device's `devices/` file.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DeviceIdentity {
    pub device_id: Uuid,
    pub name: String,
    pub box_public: [u8; 32],
    pub sign_public: [u8; 32],
}

pub(crate) struct DeviceKeys {
    pub box_secret: StaticSecret,
    pub signing: SigningKey,
}

fn public_of(device_id: Uuid, name: String, keys: &DeviceKeys) -> DeviceIdentity {
    DeviceIdentity {
        device_id,
        name,
        box_public: PublicKey::from(&keys.box_secret).to_bytes(),
        sign_public: keys.signing.verifying_key().to_bytes(),
    }
}

fn load(conn: &Connection) -> CoreResult<Option<(Uuid, String, DeviceKeys)>> {
    let row = conn
        .query_row("SELECT device_id, device_name, box_secret, sign_secret FROM sync_state WHERE id = 1", [], |r| {
            Ok((r.get(0)?, r.get(1)?, Zeroizing::new(r.get::<_, [u8; 32]>(2)?), Zeroizing::new(r.get::<_, [u8; 32]>(3)?)))
        })
        .optional()?;
    Ok(row.map(|(id, name, b, s)| {
        (id, name, DeviceKeys { box_secret: StaticSecret::from(*b), signing: SigningKey::from_bytes(&s) })
    }))
}

/// Returns the identity, creating it (with fresh keys) on first use.
pub fn ensure(conn: &Connection, name: &str) -> CoreResult<DeviceIdentity> {
    if let Some(id) = get(conn)? {
        return Ok(id);
    }
    let name = clean_name(name)?;
    let (b, s) = (Zeroizing::new(crypto::random_bytes::<32>()), Zeroizing::new(crypto::random_bytes::<32>()));
    let id = new_id();
    conn.execute(
        "INSERT INTO sync_state(id, device_id, device_name, box_secret, sign_secret) VALUES (1, ?1, ?2, ?3, ?4)",
        params![id, name, &b[..], &s[..]],
    )?;
    Ok(public_of(id, name, &DeviceKeys { box_secret: StaticSecret::from(*b), signing: SigningKey::from_bytes(&s) }))
}

pub fn get(conn: &Connection) -> CoreResult<Option<DeviceIdentity>> {
    Ok(load(conn)?.map(|(id, name, keys)| public_of(id, name, &keys)))
}

pub(crate) fn keys(conn: &Connection) -> CoreResult<Option<DeviceKeys>> {
    Ok(load(conn)?.map(|(_, _, k)| k))
}

pub fn rename(conn: &Connection, name: &str) -> CoreResult<()> {
    conn.execute("UPDATE sync_state SET device_name = ?1 WHERE id = 1", [clean_name(name)?])?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use ed25519_dalek::{Signer, Verifier, VerifyingKey};

    use super::*;
    use crate::domain::testutil;

    #[test]
    fn created_once_and_keys_match() {
        let c = testutil::db();
        assert_eq!(get(&c).unwrap(), None);
        let a = ensure(&c, "  Pixel 7 ").unwrap();
        assert_eq!(a.name, "Pixel 7");
        assert_eq!(ensure(&c, "Other").unwrap(), a);
        rename(&c, "Phone").unwrap();
        assert_eq!(get(&c).unwrap().unwrap().name, "Phone");

        let k = keys(&c).unwrap().unwrap();
        let sig = k.signing.sign(b"rotation");
        VerifyingKey::from_bytes(&a.sign_public).unwrap().verify(b"rotation", &sig).unwrap();
    }

    #[test]
    fn devices_agree_on_a_shared_secret() {
        let (c1, c2) = (testutil::db(), testutil::db());
        let (a, b) = (ensure(&c1, "A").unwrap(), ensure(&c2, "B").unwrap());
        assert_ne!(a.device_id, b.device_id);
        assert_ne!(a.box_public, b.box_public);
        let ka = keys(&c1).unwrap().unwrap().box_secret.diffie_hellman(&PublicKey::from(b.box_public));
        let kb = keys(&c2).unwrap().unwrap().box_secret.diffie_hellman(&PublicKey::from(a.box_public));
        assert_eq!(ka.as_bytes(), kb.as_bytes());
    }
}
