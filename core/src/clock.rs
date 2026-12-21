//! Wall-clock time in unix milliseconds. Every row stamps `created_at` /
//! `updated_at` with it; sync (phase 4) replaces it with a hybrid logical
//! clock on the same scale, so no data migration is needed then.

use std::time::{SystemTime, UNIX_EPOCH};

pub fn now_ms() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_millis() as i64).unwrap_or(0)
}

pub fn now_secs() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}
