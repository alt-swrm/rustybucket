//! Tombstone retention: deleted rows are kept for 90 days so every device
//! learns about the deletion, then removed for good.

use rusqlite::Connection;

use crate::error::CoreResult;

/// Hard-deletes rows for which `cond(table, key)` holds (an SQL condition on
/// the row), children first, skipping rows that something kept still
/// references. Returns the number of rows removed.
pub(crate) fn hard_delete(conn: &Connection, cond: &dyn Fn(&str, &str) -> String) -> CoreResult<usize> {
    let records = cond("record", "id");
    conn.execute(&format!("DELETE FROM record_maintenance WHERE record_id IN (SELECT id FROM record WHERE {records})"), [])?;
    for child in ["tracking_event", "record_fuel", "record_expense", "record_repair"] {
        conn.execute(&format!("DELETE FROM {child} WHERE record_id IN (SELECT id FROM record WHERE {records})"), [])?;
    }
    let mut n = conn.execute(&format!("DELETE FROM record WHERE {records}"), [])?;
    n += conn.execute(
        &format!(
            "DELETE FROM maintenance_type WHERE {}
               AND NOT EXISTS (SELECT 1 FROM record_maintenance WHERE type_id = maintenance_type.id)",
            cond("maintenance_type", "id")
        ),
        [],
    )?;
    n += conn.execute(
        &format!(
            "DELETE FROM tracked_item WHERE {}
               AND NOT EXISTS (SELECT 1 FROM tracking_event WHERE item_id = tracked_item.id)",
            cond("tracked_item", "id")
        ),
        [],
    )?;
    n += conn.execute(
        &format!(
            "DELETE FROM vehicle WHERE {}
               AND NOT EXISTS (SELECT 1 FROM record WHERE vehicle_id = vehicle.id)
               AND NOT EXISTS (SELECT 1 FROM maintenance_type WHERE vehicle_id = vehicle.id)
               AND NOT EXISTS (SELECT 1 FROM tracked_item WHERE vehicle_id = vehicle.id)",
            cond("vehicle", "id")
        ),
        [],
    )?;
    Ok(n)
}

/// How long deleted rows are kept.
pub const TOMBSTONE_RETENTION_MS: i64 = 90 * 86_400_000;

/// Removes tombstones last changed before `cutoff` (an HLC value).
pub(crate) fn purge(conn: &Connection, cutoff: i64) -> CoreResult<usize> {
    hard_delete(conn, &|_, _| format!("deleted = 1 AND updated_at < {cutoff}"))
}

/// Purge for a device that doesn't sync, run at unlock. A device in a sync
/// group purges only inside the sync cycle, after its unpushed deletions
/// went out; purging earlier could drop a deletion others never saw.
pub fn purge_unsynced(conn: &Connection, now: i64) -> CoreResult<usize> {
    let in_group: bool =
        conn.query_row("SELECT EXISTS(SELECT 1 FROM sync_state WHERE sync_id IS NOT NULL)", [], |r| r.get(0))?;
    if in_group { Ok(0) } else { purge(conn, now - TOMBSTONE_RETENTION_MS) }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::clock;
    use crate::domain::record::tests::{service, tracking};
    use crate::domain::{maintenance, record, testutil, tracking as items, vehicle};

    #[test]
    fn purges_old_tombstones_children_first() {
        let c = testutil::db();
        let v = vehicle::create(&c, &vehicle::tests::input("Car"), &vehicle::tests::names()).unwrap();
        let oil = maintenance::list(&c, &v.id).unwrap()[0].id.clone();
        let tyres = items::create(&c, &v.id, &items::tests::input("Winter tyres", Some("Tyres"))).unwrap().id;
        let r1 = record::create(&c, &service(&v.id, "2026-01-10", 10_000, &[&oil])).unwrap().id;
        let r2 = record::create(&c, &tracking(&v.id, "2026-01-11", 10_100, &tyres, record::TrackingAction::Install)).unwrap().id;
        record::delete(&c, &r1).unwrap();
        record::delete(&c, &r2).unwrap();
        let count = |sql: &str| c.query_row(sql, [], |r| r.get::<_, i64>(0)).unwrap();

        assert_eq!(purge(&c, 0).unwrap(), 0); // nothing that old
        assert_eq!(purge_unsynced(&c, clock::now_ms()).unwrap(), 0); // kept for 90 days
        // A device in a sync group leaves purging to the sync cycle.
        crate::sync::identity::ensure(&c, "Phone").unwrap();
        c.execute("UPDATE sync_state SET sync_id = zeroblob(16)", []).unwrap();
        assert_eq!(purge_unsynced(&c, clock::now_ms() + TOMBSTONE_RETENTION_MS + 1).unwrap(), 0);
        c.execute("UPDATE sync_state SET sync_id = NULL", []).unwrap();
        assert_eq!(purge_unsynced(&c, clock::now_ms() + TOMBSTONE_RETENTION_MS + 1).unwrap(), 2);
        assert_eq!(count("SELECT count(*) FROM record"), 0);
        assert_eq!(count("SELECT count(*) FROM record_maintenance") + count("SELECT count(*) FROM tracking_event"), 0);

        // Deleting the vehicle tombstones everything; all of it goes.
        vehicle::delete(&c, &v.id).unwrap();
        purge(&c, clock::now_ms() + 1).unwrap();
        assert_eq!(count("SELECT count(*) FROM vehicle") + count("SELECT count(*) FROM maintenance_type")
            + count("SELECT count(*) FROM tracked_item"), 0);
    }
}
