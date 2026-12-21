//! Key/value settings stored in the encrypted database.

use rusqlite::{Connection, OptionalExtension};

use crate::clock;
use crate::error::{CoreResult, InvalidReason};

const AUTO_LOCK_SECS: &str = "auto_lock_secs";
const MILEAGE_REMINDER_DAYS: &str = "mileage_reminder_days";

pub const DEFAULT_AUTO_LOCK_SECS: u32 = 60;
/// One day; longer would defeat the point of locking.
pub const MAX_AUTO_LOCK_SECS: u32 = 86_400;
/// Ask for a reading when a vehicle has no record for this long; 0 = off.
pub const DEFAULT_MILEAGE_REMINDER_DAYS: u32 = 30;
pub const MAX_MILEAGE_REMINDER_DAYS: u32 = 365;

fn get(conn: &Connection, key: &str) -> CoreResult<Option<String>> {
    Ok(conn
        .query_row("SELECT value FROM setting WHERE key = ?1", [key], |r| r.get(0))
        .optional()?)
}

fn set(conn: &Connection, key: &str, value: &str) -> CoreResult<()> {
    conn.execute(
        "INSERT INTO setting(key, value, updated_at) VALUES (?1, ?2, ?3)
         ON CONFLICT(key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at",
        (key, value, clock::now_ms()),
    )?;
    Ok(())
}

pub fn auto_lock_secs(conn: &Connection) -> CoreResult<u32> {
    Ok(get(conn, AUTO_LOCK_SECS)?.and_then(|v| v.parse().ok()).unwrap_or(DEFAULT_AUTO_LOCK_SECS))
}

pub fn set_auto_lock_secs(conn: &Connection, secs: u32) -> CoreResult<()> {
    if secs > MAX_AUTO_LOCK_SECS {
        return Err(InvalidReason::OutOfRange.into());
    }
    set(conn, AUTO_LOCK_SECS, &secs.to_string())
}

pub fn mileage_reminder_days(conn: &Connection) -> CoreResult<u32> {
    Ok(get(conn, MILEAGE_REMINDER_DAYS)?.and_then(|v| v.parse().ok()).unwrap_or(DEFAULT_MILEAGE_REMINDER_DAYS))
}

pub fn set_mileage_reminder_days(conn: &Connection, days: u32) -> CoreResult<()> {
    if days > MAX_MILEAGE_REMINDER_DAYS {
        return Err(InvalidReason::OutOfRange.into());
    }
    set(conn, MILEAGE_REMINDER_DAYS, &days.to_string())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::crypto::SecretKey;
    use crate::error::CoreError;
    use crate::storage::open_in_memory;

    #[test]
    fn auto_lock_default_set_and_range() {
        let c = open_in_memory(&SecretKey::generate()).unwrap();
        assert_eq!(auto_lock_secs(&c).unwrap(), DEFAULT_AUTO_LOCK_SECS);
        set_auto_lock_secs(&c, 300).unwrap();
        assert_eq!(auto_lock_secs(&c).unwrap(), 300);
        set_auto_lock_secs(&c, 0).unwrap();
        assert_eq!(auto_lock_secs(&c).unwrap(), 0);
        assert!(matches!(
            set_auto_lock_secs(&c, MAX_AUTO_LOCK_SECS + 1),
            Err(CoreError::Invalid(InvalidReason::OutOfRange))
        ));
    }
}
