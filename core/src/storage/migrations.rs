//! Forward-only schema migrations tracked in `PRAGMA user_version`.

use rusqlite::Connection;

use crate::error::{CoreError, CoreResult};

/// Index i holds the script that upgrades the schema from version i to i + 1.
const MIGRATIONS: &[&str] = &[
    include_str!("migrations/v001_initial.sql"),
    include_str!("migrations/v002_vehicles_records.sql"),
    include_str!("migrations/v003_tracking.sql"),
    include_str!("migrations/v004_sync.sql"),
    include_str!("migrations/v005_fuel_expenses.sql"),
    include_str!("migrations/v006_repairs.sql"),
    include_str!("migrations/v007_optional_odometer.sql"),
];

pub const LATEST: u32 = MIGRATIONS.len() as u32;

pub fn migrate(conn: &mut Connection) -> CoreResult<()> {
    let current: u32 = conn.pragma_query_value(None, "user_version", |r| r.get(0))?;
    if current > LATEST {
        return Err(CoreError::SchemaTooNew { found: current, supported: LATEST });
    }
    if current == LATEST {
        return Ok(());
    }
    // Rebuilding a table (the SQLite way to change a CHECK) drops a table
    // others reference. Foreign keys are off meanwhile (the pragma is a no-op
    // inside a transaction) and every reference is checked before commit.
    conn.pragma_update(None, "foreign_keys", false)?;
    let result = (|| {
        for (i, sql) in MIGRATIONS.iter().enumerate().skip(current as usize) {
            let tx = conn.transaction()?;
            tx.execute_batch(sql)?;
            let broken: i64 = tx.query_row("SELECT count(*) FROM pragma_foreign_key_check", [], |r| r.get(0))?;
            if broken > 0 {
                return Err(CoreError::Storage(format!("migration v{} broke {broken} references", i + 1)));
            }
            tx.pragma_update(None, "user_version", i as u32 + 1)?;
            tx.commit()?;
        }
        Ok(())
    })();
    conn.pragma_update(None, "foreign_keys", true)?;
    result
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::crypto::SecretKey;
    use crate::storage::open_in_memory;

    #[test]
    fn v003_keeps_records_and_their_types() {
        let mut c = open_in_memory(&SecretKey::generate()).unwrap();
        // Back to v2 with one service record (undoing v006, v005, v004, then v003).
        c.execute_batch(
            "DROP TABLE record_repair; DROP TABLE record_fuel; DROP TABLE record_expense; ALTER TABLE vehicle DROP COLUMN fuel_unit;
             DROP TABLE sync_state; DROP TABLE sync_cursor; DROP TABLE sync_epoch; DROP TABLE sync_member;
             DROP INDEX vehicle_updated; DROP INDEX maintenance_type_updated;
             DROP TABLE tracking_event; DROP TABLE tracked_item;
             CREATE TABLE record_old AS SELECT * FROM record; DROP TABLE record;
             CREATE TABLE record (
                 id BLOB PRIMARY KEY, vehicle_id BLOB NOT NULL REFERENCES vehicle(id),
                 kind TEXT NOT NULL CHECK (kind IN ('mileage', 'maintenance')), date TEXT NOT NULL,
                 odometer INTEGER NOT NULL, cost INTEGER, notes TEXT NOT NULL DEFAULT '',
                 created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, deleted INTEGER NOT NULL DEFAULT 0
             ) STRICT;
             DROP TABLE record_old;
             INSERT INTO vehicle(id, name, distance_unit, currency_code, created_at, updated_at)
                 VALUES (x'01010101010101010101010101010101', 'A', 'km', 'EUR', 1, 1);
             INSERT INTO maintenance_type(id, vehicle_id, name, interval_months, created_at, updated_at)
                 VALUES (x'02020202020202020202020202020202', x'01010101010101010101010101010101', 'Oil', 12, 1, 1);
             INSERT INTO record(id, vehicle_id, kind, date, odometer, cost, created_at, updated_at)
                 VALUES (x'03030303030303030303030303030303', x'01010101010101010101010101010101',
                         'maintenance', '2026-01-01', 100, 5000, 1, 1);
             INSERT INTO record_maintenance VALUES
                 (x'03030303030303030303030303030303', x'02020202020202020202020202020202');
             PRAGMA user_version = 2;",
        )
        .unwrap();
        migrate(&mut c).unwrap();
        let (kind, cost): (String, i64) =
            c.query_row("SELECT kind, cost FROM record", [], |r| Ok((r.get(0)?, r.get(1)?))).unwrap();
        assert_eq!((kind.as_str(), cost), ("maintenance", 5000));
        let links: i64 = c.query_row("SELECT count(*) FROM record_maintenance", [], |r| r.get(0)).unwrap();
        assert_eq!(links, 1);
        let fk: bool = c.pragma_query_value(None, "foreign_keys", |r| r.get(0)).unwrap();
        assert!(fk);
        // The new kind is accepted.
        c.execute("UPDATE record SET kind = 'tracking'", []).unwrap();
    }

    #[test]
    fn refuses_newer_schema() {
        let mut c = open_in_memory(&SecretKey::generate()).unwrap();
        c.pragma_update(None, "user_version", LATEST + 1).unwrap();
        assert!(matches!(migrate(&mut c), Err(CoreError::SchemaTooNew { .. })));
    }
}
