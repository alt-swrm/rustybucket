//! Forward-only schema migrations tracked in `PRAGMA user_version`.

use rusqlite::Connection;

use crate::error::{CoreError, CoreResult};

/// Index i holds the script that upgrades the schema from version i to i + 1.
const MIGRATIONS: &[&str] = &[
    include_str!("migrations/v001_initial.sql"),
    include_str!("migrations/v002_vehicles_records.sql"),
];

pub const LATEST: u32 = MIGRATIONS.len() as u32;

pub fn migrate(conn: &mut Connection) -> CoreResult<()> {
    let current: u32 = conn.pragma_query_value(None, "user_version", |r| r.get(0))?;
    if current > LATEST {
        return Err(CoreError::SchemaTooNew { found: current, supported: LATEST });
    }
    for (i, sql) in MIGRATIONS.iter().enumerate().skip(current as usize) {
        let tx = conn.transaction()?;
        tx.execute_batch(sql)?;
        tx.pragma_update(None, "user_version", i as u32 + 1)?;
        tx.commit()?;
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::crypto::SecretKey;
    use crate::storage::open_in_memory;

    #[test]
    fn refuses_newer_schema() {
        let mut c = open_in_memory(&SecretKey::generate()).unwrap();
        c.pragma_update(None, "user_version", LATEST + 1).unwrap();
        assert!(matches!(migrate(&mut c), Err(CoreError::SchemaTooNew { .. })));
    }
}
