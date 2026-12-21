//! Business entities and rules. Functions take a `&Connection`; callers that
//! need atomicity pass a `rusqlite::Transaction` (it derefs to `Connection`).

pub mod costs;
pub mod date;
pub mod export;
pub mod forecast;
pub mod fuel;
pub mod maintenance;
pub mod record;
pub mod reminders;
pub mod settings;
pub mod tracking;
pub mod vehicle;

use uuid::Uuid;

use crate::error::{CoreResult, InvalidReason};

pub fn new_id() -> Uuid {
    Uuid::now_v7()
}

pub fn parse_id(s: &str) -> CoreResult<Uuid> {
    Uuid::parse_str(s).map_err(|_| InvalidReason::InvalidId.into())
}

/// Trims and rejects empty names.
pub(crate) fn clean_name(name: &str) -> CoreResult<String> {
    let n = name.trim();
    if n.is_empty() { Err(InvalidReason::EmptyName.into()) } else { Ok(n.to_string()) }
}

/// Trims; empty becomes `None`.
pub(crate) fn clean_opt(s: Option<&str>) -> Option<String> {
    s.map(str::trim).filter(|s| !s.is_empty()).map(str::to_string)
}

#[cfg(test)]
pub(crate) mod testutil {
    use rusqlite::Connection;

    use crate::crypto::SecretKey;
    use crate::storage;

    pub fn db() -> Connection {
        storage::open_in_memory(&SecretKey::generate()).unwrap()
    }
}
