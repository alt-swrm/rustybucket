//! Encrypted backups (`.rbbak`) and restore (replace or merge). Same design
//! as RustyCoin's, with its own file marker and crypto label.
//!
//! File layout:
//! ```text
//! "RBBAK\0" | u16 format version (LE) | u32 header length (LE) | header JSON | payload
//! ```
//! The payload is a SQLCipher database encrypted with a random key (K_bak);
//! the header carries K_bak wrapped by Argon2id(password). So plaintext never
//! touches disk, and SQLCipher's per-page HMAC detects tampering with the data.

use std::fs;
use std::io::{Read, Write};
use std::path::Path;

use base64::Engine;
use base64::engine::general_purpose::STANDARD as B64;
use rusqlite::Connection;
use serde::{Deserialize, Serialize};

use crate::crypto::{self, KdfParams, SALT_LEN};
use crate::error::{CoreError, CoreResult, InvalidReason};
use crate::storage::{self, ScratchDb};
use crate::clock;
use crate::sync::merge;

const MAGIC: &[u8; 6] = b"RBBAK\0";
const FORMAT_VERSION: u16 = 1;
const MAX_HEADER_LEN: u32 = 64 * 1024;
pub const MIN_PASSWORD_LEN: usize = 8;

#[derive(Debug, Serialize, Deserialize)]
struct Header {
    kdf: KdfParams,
    salt: String,
    nonce: String,
    wrapped_key: String,
    created_at: i64,
    schema_version: u32,
    app_version: String,
}

/// What a backup contains, shown before restoring.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct BackupInfo {
    pub created_at: i64,
    pub schema_version: u32,
    pub app_version: String,
    pub vehicles: i64,
    pub records: i64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RestoreMode {
    /// Discard current data and take the backup's.
    Replace,
    /// Combine by id; where both have a record, the more recently changed wins.
    Merge,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RestoreSummary {
    pub vehicles_before: i64,
    pub vehicles_after: i64,
    pub records_before: i64,
    pub records_after: i64,
}

fn aad(salt: &[u8], created_at: i64) -> Vec<u8> {
    let mut a = b"rustybucket/backup/v1/".to_vec();
    a.extend_from_slice(salt);
    a.extend_from_slice(&created_at.to_le_bytes());
    a
}

fn check_password(password: &str) -> CoreResult<()> {
    if password.chars().count() < MIN_PASSWORD_LEN {
        return Err(CoreError::WeakSecret);
    }
    Ok(())
}

fn count(conn: &Connection, schema: &str, table: &str) -> CoreResult<i64> {
    Ok(conn.query_row(&format!("SELECT count(*) FROM {schema}.{table} WHERE deleted = 0"), [], |r| r.get(0))?)
}

/// Writes an encrypted backup of the open database to `out_path`.
/// `work_dir` holds a temporary (encrypted) copy while the file is built.
pub fn export(conn: &Connection, password: &str, out_path: &Path, work_dir: &Path, kdf: KdfParams)
    -> CoreResult<BackupInfo> {
    check_password(password)?;
    let tmp = ScratchDb::new(work_dir, "backup");
    tmp.attach(conn, "bak")?;
    let exported = (|| -> CoreResult<()> {
        conn.query_row("SELECT sqlcipher_export('bak')", [], |_| Ok(()))?;
        // sqlcipher_export copies schema and data but not user_version.
        conn.pragma_update(Some("bak"), "user_version", storage::SCHEMA_VERSION)?;
        // This device's sync identity, credentials and key stay on this device.
        for t in crate::sync::LOCAL_TABLES {
            conn.execute(&format!("DELETE FROM bak.{t}"), [])?;
        }
        Ok(())
    })();
    conn.execute("DETACH DATABASE bak", [])?;
    exported?;

    let salt: [u8; SALT_LEN] = crypto::random_bytes();
    let created_at = clock::now_ms();
    let kek = crypto::derive_key(password.as_bytes(), &salt, kdf)?;
    let (nonce, wrapped) = crypto::wrap(&kek, &tmp.key, &aad(&salt, created_at));
    let header = Header {
        kdf,
        salt: B64.encode(salt),
        nonce: B64.encode(nonce),
        wrapped_key: B64.encode(wrapped),
        created_at,
        schema_version: storage::SCHEMA_VERSION,
        app_version: env!("CARGO_PKG_VERSION").to_string(),
    };
    let header_json = serde_json::to_vec(&header).expect("serializable");

    let out_tmp = out_path.with_extension("rbbak.part");
    {
        let mut out = fs::File::create(&out_tmp)?;
        out.write_all(MAGIC)?;
        out.write_all(&FORMAT_VERSION.to_le_bytes())?;
        out.write_all(&(header_json.len() as u32).to_le_bytes())?;
        out.write_all(&header_json)?;
        out.write_all(&fs::read(&tmp.path)?)?;
        out.sync_all()?;
    }
    fs::rename(&out_tmp, out_path)?;
    Ok(BackupInfo {
        created_at,
        schema_version: storage::SCHEMA_VERSION,
        app_version: header.app_version,
        vehicles: count(conn, "main", "vehicle")?,
        records: count(conn, "main", "record")?,
    })
}

/// A backup decrypted into a temporary (still encrypted) database file,
/// upgraded to the current schema. Deleted on drop.
struct Opened {
    db: ScratchDb,
    header: Header,
}

fn open_backup(path: &Path, password: &str, work_dir: &Path) -> CoreResult<Opened> {
    let mut f = fs::File::open(path)?;
    let mut fixed = [0u8; 12];
    f.read_exact(&mut fixed).map_err(|_| InvalidReason::NotABackup)?;
    if &fixed[..6] != MAGIC {
        return Err(InvalidReason::NotABackup.into());
    }
    let version = u16::from_le_bytes([fixed[6], fixed[7]]);
    if version != FORMAT_VERSION {
        return Err(CoreError::SchemaTooNew { found: version as u32, supported: FORMAT_VERSION as u32 });
    }
    let header_len = u32::from_le_bytes([fixed[8], fixed[9], fixed[10], fixed[11]]);
    if header_len > MAX_HEADER_LEN {
        return Err(InvalidReason::NotABackup.into());
    }
    let mut header_json = vec![0u8; header_len as usize];
    f.read_exact(&mut header_json).map_err(|_| InvalidReason::NotABackup)?;
    let header: Header = serde_json::from_slice(&header_json).map_err(|_| InvalidReason::NotABackup)?;
    if header.schema_version > storage::SCHEMA_VERSION {
        return Err(CoreError::SchemaTooNew { found: header.schema_version, supported: storage::SCHEMA_VERSION });
    }
    let b64 = |s: &str| B64.decode(s).map_err(|_| CoreError::from(InvalidReason::NotABackup));
    let salt = b64(&header.salt)?;
    let kek = crypto::derive_key(password.as_bytes(), &salt, header.kdf)?;
    let key = crypto::unwrap(&kek, &b64(&header.nonce)?, &b64(&header.wrapped_key)?, &aad(&salt, header.created_at))?;

    let db = ScratchDb::with_key(work_dir, "restore", key);
    {
        let mut out = fs::File::create(&db.path)?;
        std::io::copy(&mut f, &mut out)?;
        out.sync_all()?;
    }
    let opened = Opened { db, header };
    // Validates page HMACs on read and upgrades older backups to the current schema.
    let conn = opened.db.open().map_err(|e| match e {
        CoreError::WrongKeyOrCorrupt => CoreError::from(InvalidReason::NotABackup),
        other => other,
    })?;
    conn.query_row("PRAGMA quick_check", [], |r| r.get::<_, String>(0))
        .ok()
        .filter(|s| s == "ok")
        .ok_or(InvalidReason::NotABackup)?;
    conn.pragma_update(None, "journal_mode", "DELETE")?; // no -wal sidecar for ATTACH later
    Ok(opened)
}

/// Checks the password and describes a backup without changing anything.
pub fn inspect(path: &Path, password: &str, work_dir: &Path) -> CoreResult<BackupInfo> {
    let b = open_backup(path, password, work_dir)?;
    let conn = b.db.open()?;
    Ok(BackupInfo {
        created_at: b.header.created_at,
        schema_version: b.header.schema_version,
        app_version: b.header.app_version.clone(),
        vehicles: count(&conn, "main", "vehicle")?,
        records: count(&conn, "main", "record")?,
    })
}

/// Restores a backup into the open database, in one transaction.
pub fn restore(conn: &mut Connection, path: &Path, password: &str, work_dir: &Path, mode: RestoreMode)
    -> CoreResult<RestoreSummary> {
    let b = open_backup(path, password, work_dir)?;
    let vehicles_before = count(conn, "main", "vehicle")?;
    let records_before = count(conn, "main", "record")?;

    b.db.attach(conn, "b")?;
    let result = (|| -> CoreResult<()> {
        let tx = conn.transaction()?;
        if mode == RestoreMode::Replace {
            for t in ["record_maintenance", "tracking_event", "record", "tracked_item", "maintenance_type", "vehicle", "setting"] {
                tx.execute(&format!("DELETE FROM main.{t}"), [])?;
            }
        }
        merge::merge_from(&tx, "b")?;
        // Settings: Replace takes the backup's; Merge only fills in missing keys.
        tx.execute(
            if mode == RestoreMode::Replace {
                "INSERT OR REPLACE INTO main.setting (key, value, updated_at) SELECT key, value, updated_at FROM b.setting"
            } else {
                "INSERT OR IGNORE INTO main.setting (key, value, updated_at) SELECT key, value, updated_at FROM b.setting"
            },
            [],
        )?;
        // With sync on, the next cycle pushes everything again (others skip
        // what they have). Replace also re-pulls the group's state, so it
        // ends up as a merge.
        tx.execute("UPDATE sync_state SET push_watermark = 0", [])?;
        if mode == RestoreMode::Replace {
            tx.execute("DELETE FROM sync_cursor", [])?;
        }
        tx.commit()?;
        Ok(())
    })();
    conn.execute("DETACH DATABASE b", [])?;
    result?;
    Ok(RestoreSummary {
        vehicles_before,
        vehicles_after: count(conn, "main", "vehicle")?,
        records_before,
        records_after: count(conn, "main", "record")?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::crypto::SecretKey;
    use crate::domain::record::tests::service;
    use crate::domain::record::{self, RecordInput};
    use crate::domain::{maintenance, settings, vehicle};

    const PW: &str = "backup-pass";

    fn db(dir: &Path, name: &str) -> Connection {
        storage::open(&dir.join(name), &SecretKey::generate()).unwrap()
    }

    fn car(c: &Connection, name: &str) -> String {
        vehicle::create(c, &vehicle::tests::input(name), &vehicle::tests::names()).unwrap().id
    }

    fn oil_change(c: &Connection, vehicle: &str, notes: &str) -> String {
        let oil = maintenance::list(c, vehicle).unwrap()[0].id.clone();
        record::create(c, &RecordInput { notes: notes.into(), ..service(vehicle, "2026-01-10", 10_000, &[&oil]) }).unwrap().id
    }

    fn notes(c: &Connection) -> Vec<String> {
        let mut n: Vec<String> = vehicle::list(c)
            .unwrap()
            .iter()
            .flat_map(|v| record::list(c, &v.id).unwrap())
            .map(|r| r.notes)
            .collect();
        n.sort();
        n
    }

    #[test]
    fn export_inspect_and_wrong_password() {
        let dir = tempfile::tempdir().unwrap();
        let c = db(dir.path(), "a.db");
        let v = car(&c, "Car");
        oil_change(&c, &v, "Castrol");
        let out = dir.path().join("x.rbbak");
        let info = export(&c, PW, &out, dir.path(), KdfParams::TEST).unwrap();
        assert_eq!((info.vehicles, info.records), (1, 1));

        let bytes = fs::read(&out).unwrap();
        assert!(bytes.starts_with(MAGIC));
        assert!(!bytes.windows(7).any(|w| w == b"Castrol"), "payload must be encrypted");

        // The sync identity (device keys, credentials) never goes into a backup.
        crate::sync::identity::ensure(&c, "Phone").unwrap();
        export(&c, PW, &out, dir.path(), KdfParams::TEST).unwrap();
        let opened = open_backup(&out, PW, dir.path()).unwrap();
        let bc = opened.db.open().unwrap();
        assert_eq!(crate::sync::identity::get(&bc).unwrap(), None);
        drop((bc, opened));

        let seen = inspect(&out, PW, dir.path()).unwrap();
        assert_eq!((seen.vehicles, seen.records), (1, 1));
        assert!(matches!(inspect(&out, "wrong-password", dir.path()), Err(CoreError::WrongCredentials)));
        assert!(matches!(export(&c, "short", &out, dir.path(), KdfParams::TEST), Err(CoreError::WeakSecret)));

        // Tampering with the payload is detected.
        let mut bad = bytes.clone();
        let n = bad.len();
        bad[n - 100] ^= 0xff;
        fs::write(dir.path().join("bad.rbbak"), &bad).unwrap();
        assert!(inspect(&dir.path().join("bad.rbbak"), PW, dir.path()).is_err());
        fs::write(dir.path().join("junk.rbbak"), b"hello").unwrap();
        assert!(matches!(
            inspect(&dir.path().join("junk.rbbak"), PW, dir.path()),
            Err(CoreError::Invalid(InvalidReason::NotABackup))
        ));
        // No temporary files left behind.
        let leftovers: Vec<_> = fs::read_dir(dir.path()).unwrap()
            .filter_map(|e| e.ok()?.file_name().into_string().ok())
            .filter(|n| n.starts_with("backup-") || n.starts_with("restore-") || n.ends_with(".part"))
            .collect();
        assert!(leftovers.is_empty(), "{leftovers:?}");
    }

    #[test]
    fn replace_and_merge() {
        let dir = tempfile::tempdir().unwrap();
        let src = db(dir.path(), "src.db");
        let v = car(&src, "Car");
        let first = oil_change(&src, &v, "first");
        oil_change(&src, &v, "second");
        settings::set_mileage_reminder_days(&src, 14).unwrap();
        let out = dir.path().join("b.rbbak");
        export(&src, PW, &out, dir.path(), KdfParams::TEST).unwrap();

        // Replace: the target's own data disappears, the backup's arrives.
        let mut dst = db(dir.path(), "dst.db");
        let other = car(&dst, "Other");
        oil_change(&dst, &other, "local only");
        let s = restore(&mut dst, &out, PW, dir.path(), RestoreMode::Replace).unwrap();
        assert_eq!((s.vehicles_before, s.vehicles_after, s.records_after), (1, 1, 2));
        assert_eq!(notes(&dst), ["first", "second"]);
        assert_eq!(settings::mileage_reminder_days(&dst).unwrap(), 14);

        // Merge: both sides' data stays; a newer local edit survives.
        let mut m = db(dir.path(), "m.db");
        let local = car(&m, "Local");
        oil_change(&m, &local, "local only");
        settings::set_mileage_reminder_days(&m, 7).unwrap();
        restore(&mut m, &out, PW, dir.path(), RestoreMode::Merge).unwrap();
        assert_eq!(notes(&m), ["first", "local only", "second"]);
        let r = record::get(&m, crate::domain::parse_id(&first).unwrap()).unwrap();
        record::update(&m, &first, &RecordInput {
            vehicle_id: r.vehicle_id, kind: r.kind, date: r.date, odometer: r.odometer, cost: r.cost,
            notes: "first (fixed)".into(), type_ids: r.type_ids, tracking: r.tracking,
        }).unwrap();
        restore(&mut m, &out, PW, dir.path(), RestoreMode::Merge).unwrap();
        assert_eq!(notes(&m), ["first (fixed)", "local only", "second"]);
        assert_eq!(vehicle::list(&m).unwrap().len(), 2);
        // Merge keeps the target's settings (and only fills in missing ones).
        assert_eq!(settings::mileage_reminder_days(&m).unwrap(), 7);
    }
}
