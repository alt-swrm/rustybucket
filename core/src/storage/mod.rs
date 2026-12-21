//! SQLCipher-backed storage.

mod migrations;

use std::fs;
use std::path::{Path, PathBuf};

use rusqlite::Connection;
use zeroize::Zeroizing;

use crate::crypto::SecretKey;
use crate::error::{CoreError, CoreResult};

pub use migrations::LATEST as SCHEMA_VERSION;

/// Opens (or creates) an encrypted database, verifies the key and migrates the schema.
pub fn open(path: &Path, key: &SecretKey) -> CoreResult<Connection> {
    crate::profile::set();
    let mut conn = Connection::open(path)?;
    apply_key(&conn, key)?;
    conn.pragma_update(None, "journal_mode", "WAL")?;
    migrations::migrate(&mut conn)?;
    crate::clock::seed(&conn)?;
    Ok(conn)
}

pub fn open_in_memory(key: &SecretKey) -> CoreResult<Connection> {
    crate::profile::set();
    let mut conn = Connection::open_in_memory()?;
    apply_key(&conn, key)?;
    migrations::migrate(&mut conn)?;
    Ok(conn)
}

fn apply_key(conn: &Connection, key: &SecretKey) -> CoreResult<()> {
    conn.pragma_update(None, "key", &*pragma_literal(key))?;
    // SQLCipher checks the key lazily; force a read so a wrong key fails here.
    conn.query_row("SELECT count(*) FROM sqlite_master", [], |_| Ok(()))?;
    conn.pragma_update(None, "foreign_keys", true)?;
    // Big sorts and temp tables stay in memory, never in unencrypted temp files.
    conn.pragma_update(None, "temp_store", "MEMORY")?;
    Ok(())
}

/// SQLCipher raw-key literal `x'<64 hex>'`. Skips SQLCipher's own KDF, since
/// the DEK is already uniformly random.
fn pragma_literal(key: &SecretKey) -> Zeroizing<String> {
    let mut s = Zeroizing::new(String::with_capacity(2 * key.expose().len() + 3));
    s.push_str("x'");
    for b in key.expose() {
        s.push(char::from_digit((b >> 4) as u32, 16).unwrap());
        s.push(char::from_digit((b & 0xf) as u32, 16).unwrap());
    }
    s.push('\'');
    s
}

/// A temporary encrypted database file (backup copy, restore copy, sync
/// snapshot) with its own random key. Deleted on drop.
pub(crate) struct ScratchDb {
    pub path: PathBuf,
    pub key: SecretKey,
}

impl ScratchDb {
    pub fn new(dir: &Path, stem: &str) -> Self {
        Self::with_key(dir, stem, SecretKey::generate())
    }

    pub fn with_key(dir: &Path, stem: &str, key: SecretKey) -> Self {
        let tag: [u8; 8] = crate::crypto::random_bytes();
        let name = format!("{stem}-{}.db", tag.iter().map(|b| format!("{b:02x}")).collect::<String>());
        Self { path: dir.join(name), key }
    }

    /// Attaches the file to `conn` as `schema`. Not allowed inside a transaction.
    pub fn attach(&self, conn: &Connection, schema: &str) -> CoreResult<()> {
        conn.execute(
            &format!("ATTACH DATABASE ?1 AS {schema} KEY ?2"),
            (self.path.to_string_lossy(), &*pragma_literal(&self.key)),
        )?;
        Ok(())
    }

    pub fn open(&self) -> CoreResult<Connection> {
        open(&self.path, &self.key)
    }
}

impl Drop for ScratchDb {
    fn drop(&mut self) {
        for suffix in ["", "-wal", "-shm", "-journal"] {
            let _ = fs::remove_file(format!("{}{suffix}", self.path.display()));
        }
    }
}

pub fn cipher_version(conn: &Connection) -> CoreResult<String> {
    conn.query_row("PRAGMA cipher_version", [], |r| r.get(0)).map_err(CoreError::from)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn roundtrip_and_wrong_key() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("t.db");
        let key = SecretKey::generate();

        {
            let c = open(&path, &key).unwrap();
            c.execute("INSERT INTO setting(key, value) VALUES ('k', 'héllo')", []).unwrap();
        }

        let c = open(&path, &key).unwrap();
        let v: String = c.query_row("SELECT value FROM setting", [], |r| r.get(0)).unwrap();
        assert_eq!(v, "héllo");
        let ver: u32 = c.pragma_query_value(None, "user_version", |r| r.get(0)).unwrap();
        assert_eq!(ver, SCHEMA_VERSION);
        drop(c);

        let raw = std::fs::read(&path).unwrap();
        assert!(!raw.starts_with(b"SQLite format 3"), "file must be encrypted");

        assert!(matches!(open(&path, &SecretKey::generate()), Err(CoreError::WrongKeyOrCorrupt)));
    }
}
