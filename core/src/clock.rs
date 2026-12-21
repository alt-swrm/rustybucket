//! Timestamps for `created_at` / `updated_at`: a hybrid logical clock
//! (rustykit::hlc) in unix milliseconds that never runs backwards, so sync
//! can let the newer row win even if a device's wall clock was moved back.

use rusqlite::Connection;

use crate::error::CoreResult;

pub use rustykit::hlc::wall_ms;

/// Tables whose rows carry an HLC `updated_at`.
pub const VERSIONED_TABLES: &[&str] = &["setting", "vehicle", "maintenance_type", "record", "tracked_item"];

/// A fresh HLC timestamp for a row being written.
pub fn now_ms() -> i64 {
    rustykit::hlc::now()
}

/// Observes the newest `updated_at` in the database, so the clock never runs
/// behind stored data.
pub fn seed(conn: &Connection) -> CoreResult<()> {
    Ok(rustykit::hlc::seed(conn, VERSIONED_TABLES)?)
}
