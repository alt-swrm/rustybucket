//! Merging another copy of the data into the open database. Shared by backup
//! Merge/Replace, snapshot apply and batch apply. The other copy sits in an
//! attached schema with the same tables.
//!
//! Rule: per row, the newer `updated_at` wins, deletions included. Equal
//! versions with different contents are broken by comparing the rows, so all
//! devices pick the same winner. On top of that:
//! - a winning record brings its child rows (maintenance types covered,
//!   tracking event): they have no version of their own;
//! - a live row that references a deleted vehicle, maintenance type or
//!   tracked item brings it back, so nothing silently disappears.
//!
//! Names aren't unique in the schema (only the editors refuse duplicates), so
//! two devices that each add "Car" end up with two vehicles; one can be
//! renamed. Merging them would mean guessing that they are the same car.

use rusqlite::{Connection, params};
use uuid::Uuid;

use crate::clock;
use crate::error::CoreResult;

/// Synced tables with their key column, parents first.
pub(crate) const TABLES: &[(&str, &str)] =
    &[("vehicle", "id"), ("maintenance_type", "id"), ("tracked_item", "id"), ("record", "id")];

/// Rows without a version of their own that travel with their record:
/// (table, column pointing at the record).
pub(crate) const CHILDREN: &[(&str, &str)] = &[
    ("record_maintenance", "record_id"),
    ("tracking_event", "record_id"),
    ("record_fuel", "record_id"),
    ("record_expense", "record_id"),
    ("record_repair", "record_id"),
];

#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct MergeOutcome {
    /// Records whose version came from the other copy.
    pub records_taken: Vec<Uuid>,
    /// Other rows (vehicles, maintenance types, tracked items) taken from the other copy.
    pub other_rows_taken: usize,
    /// Rows this merge changed itself (revived parents). They carry fresh
    /// versions, so a sync pushes them.
    pub rows_reversioned: usize,
}

impl MergeOutcome {
    pub fn absorb(&mut self, other: MergeOutcome) {
        self.records_taken.extend(other.records_taken);
        self.other_rows_taken += other.other_rows_taken;
        self.rows_reversioned += other.rows_reversioned;
    }

    pub fn rows_taken(&self) -> usize {
        self.records_taken.len() + self.other_rows_taken
    }
}

pub(crate) fn columns(conn: &Connection, schema: &str, table: &str) -> CoreResult<Vec<String>> {
    Ok(conn
        .prepare(&format!("PRAGMA {schema}.table_info({table})"))?
        .query_map([], |r| r.get::<_, String>(1))?
        .collect::<Result<_, _>>()?)
}

/// Merges schema `src` into `main`. Run inside a transaction.
pub fn merge_from(conn: &Connection, src: &str) -> CoreResult<MergeOutcome> {
    conn.pragma_update(None, "defer_foreign_keys", true)?;
    let mut out = MergeOutcome::default();

    // 1. Upsert, tombstones first (kept from RustyCoin, where a row being
    //    deleted must free a unique key before another row takes it).
    for (table, key) in TABLES {
        let cols = columns(conn, "main", table)?;
        let list = cols.join(", ");
        let compared: Vec<&String> = cols.iter().filter(|c| c.as_str() != *key).collect();
        let updates = compared.iter().map(|c| format!("{c} = excluded.{c}")).collect::<Vec<_>>().join(", ");
        let tuple = |side: &str| {
            compared.iter().map(|c| format!("ifnull({side}.{c}, x'')")).collect::<Vec<_>>().join(", ")
        };
        let upsert_sql = |filter: &str| {
            format!(
                "INSERT INTO main.{table} ({list}) SELECT {list} FROM {src}.{table} WHERE {filter}
                 ON CONFLICT({key}) DO UPDATE SET {updates}
                 WHERE excluded.updated_at > main.{table}.updated_at
                    OR (excluded.updated_at = main.{table}.updated_at
                        AND ({ex}) > ({mn}))
                 RETURNING {key}",
                ex = tuple("excluded"),
                mn = tuple(&format!("main.{table}")),
            )
        };
        for filter in ["deleted = 1", "deleted = 0"] {
            let mut stmt = conn.prepare(&upsert_sql(filter))?;
            if *table == "record" {
                let ids: Vec<Uuid> = stmt.query_map([], |r| r.get(0))?.collect::<Result<_, _>>()?;
                out.records_taken.extend(ids);
            } else {
                let mut rows = stmt.query([])?;
                while rows.next()?.is_some() {
                    out.other_rows_taken += 1;
                }
            }
        }
    }

    // 2. Winning records bring their child rows.
    conn.execute_batch("CREATE TEMP TABLE IF NOT EXISTS merge_taken(id BLOB PRIMARY KEY); DELETE FROM merge_taken;")?;
    {
        let mut ins = conn.prepare("INSERT INTO merge_taken(id) VALUES (?1)")?;
        for id in &out.records_taken {
            ins.execute([id])?;
        }
    }
    for (child, parent) in CHILDREN {
        let cols = columns(conn, "main", child)?.join(", ");
        conn.execute_batch(&format!(
            "DELETE FROM main.{child} WHERE {parent} IN (SELECT id FROM merge_taken);
             INSERT OR IGNORE INTO main.{child} ({cols})
                 SELECT {cols} FROM {src}.{child} WHERE {parent} IN (SELECT id FROM merge_taken);"
        ))?;
    }
    conn.execute_batch("DROP TABLE merge_taken;")?;

    // 3. Live rows referencing deleted ones bring them back.
    out.rows_reversioned += revive(conn, clock::now_ms())?;
    Ok(out)
}

/// Undeletes parents that live rows still use. Maintenance types and tracked
/// items first: bringing one back can make its vehicle needed too.
fn revive(conn: &Connection, now: i64) -> CoreResult<usize> {
    let mut n = conn.execute(
        "UPDATE maintenance_type SET deleted = 0, updated_at = ?1 WHERE deleted = 1 AND id IN (
             SELECT rm.type_id FROM record_maintenance rm JOIN record r ON r.id = rm.record_id AND r.deleted = 0)",
        params![now],
    )?;
    n += conn.execute(
        "UPDATE tracked_item SET deleted = 0, updated_at = ?1 WHERE deleted = 1 AND id IN (
             SELECT e.item_id FROM tracking_event e JOIN record r ON r.id = e.record_id AND r.deleted = 0)",
        params![now],
    )?;
    n += conn.execute(
        "UPDATE vehicle SET deleted = 0, updated_at = ?1 WHERE deleted = 1 AND (
             EXISTS (SELECT 1 FROM record WHERE vehicle_id = vehicle.id AND deleted = 0)
          OR EXISTS (SELECT 1 FROM maintenance_type WHERE vehicle_id = vehicle.id AND deleted = 0)
          OR EXISTS (SELECT 1 FROM tracked_item WHERE vehicle_id = vehicle.id AND deleted = 0))",
        params![now],
    )?;
    Ok(n)
}

/// Everything that must agree between devices after syncing: every synced
/// row except versions, plus child rows.
#[cfg(test)]
pub(crate) fn state(c: &Connection) -> Vec<String> {
    let mut out = Vec::new();
    let rows = |sql: &str| -> Vec<String> {
        c.prepare(sql).unwrap().query_map([], |r| r.get::<_, String>(0)).unwrap().map(|r| r.unwrap()).collect()
    };
    for (table, key) in TABLES.iter().chain(CHILDREN) {
        let cols: Vec<String> = columns(c, "main", table)
            .unwrap()
            .into_iter()
            .filter(|col| col != "updated_at")
            .map(|col| format!("quote({col})"))
            .collect();
        out.extend(rows(&format!("SELECT '{table}:' || {} FROM {table} ORDER BY 1, {key}", cols.join(" || '|' || "))));
    }
    out
}

/// Panics with the rows that differ, if any.
#[cfg(test)]
pub(crate) fn assert_same_state(a: &Connection, b: &Connection) {
    let (sa, sb) = (state(a), state(b));
    let only_a: Vec<_> = sa.iter().filter(|r| !sb.contains(r)).collect();
    let only_b: Vec<_> = sb.iter().filter(|r| !sa.contains(r)).collect();
    assert!(only_a.is_empty() && only_b.is_empty(), "devices diverged:\n a: {only_a:#?}\n b: {only_b:#?}");
}

#[cfg(test)]
mod tests {
    use std::path::{Path, PathBuf};

    use super::*;
    use crate::crypto::SecretKey;
    use crate::domain::record::tests::{mileage, service, tracking};
    use crate::domain::record::{self, TrackingAction};
    use crate::domain::{maintenance, tracking as items, vehicle};
    use crate::storage;

    /// One "device": an encrypted database file and its key.
    struct Dev {
        c: Connection,
        path: PathBuf,
        key: SecretKey,
    }

    fn lit(key: &SecretKey) -> String {
        format!("x'{}'", key.expose().iter().map(|b| format!("{b:02x}")).collect::<String>())
    }

    fn device(dir: &Path, name: &str) -> Dev {
        let (path, key) = (dir.join(name), SecretKey::generate());
        let c = storage::open(&path, &key).unwrap();
        Dev { c, path, key }
    }

    /// A second device starting from a copy of `from`'s data.
    fn clone(from: &Dev, dir: &Path, name: &str) -> Dev {
        let (path, key) = (dir.join(name), SecretKey::generate());
        from.c.execute("ATTACH DATABASE ?1 AS c KEY ?2", (path.to_string_lossy(), lit(&key))).unwrap();
        from.c.query_row("SELECT sqlcipher_export('c')", [], |_| Ok(())).unwrap();
        from.c.pragma_update(Some("c"), "user_version", storage::SCHEMA_VERSION).unwrap();
        from.c.execute("DETACH DATABASE c", []).unwrap();
        Dev { c: storage::open(&path, &key).unwrap(), path, key }
    }

    fn merge(into: &mut Dev, from: &Dev) -> MergeOutcome {
        into.c.execute("ATTACH DATABASE ?1 AS src KEY ?2", (from.path.to_string_lossy(), lit(&from.key))).unwrap();
        let tx = into.c.transaction().unwrap();
        let out = merge_from(&tx, "src").unwrap();
        tx.commit().unwrap();
        into.c.execute("DETACH DATABASE src", []).unwrap();
        out
    }

    fn sync_both(a: &mut Dev, b: &mut Dev) {
        merge(a, b);
        merge(b, a);
        assert_same_state(&a.c, &b.c);
    }

    fn car(c: &Connection) -> (String, String) {
        let v = vehicle::create(c, &vehicle::tests::input("Car"), &vehicle::tests::names()).unwrap();
        let oil = maintenance::list(c, &v.id).unwrap()[0].id.clone();
        (v.id, oil)
    }

    fn notes(c: &Connection, vehicle: &str) -> Vec<String> {
        let mut n: Vec<String> = record::list(c, vehicle).unwrap().into_iter().map(|r| r.notes).collect();
        n.sort();
        n
    }

    fn edit_notes(c: &Connection, id: &str, notes: &str) {
        let r = record::get(c, crate::domain::parse_id(id).unwrap()).unwrap();
        let input = record::RecordInput { notes: notes.into(), ..r.to_input() };
        record::update(c, id, &input).unwrap();
    }

    #[test]
    fn newer_change_wins_including_deletions() {
        let dir = tempfile::tempdir().unwrap();
        let mut a = device(dir.path(), "a.db");
        let (v, oil) = car(&a.c);
        let r1 = record::create(&a.c, &mileage(&v, "2026-01-01", 1_000)).unwrap().id;
        let r2 = record::create(&a.c, &service(&v, "2026-02-01", 2_000, &[&oil])).unwrap().id;
        let mut b = clone(&a, dir.path(), "b.db");

        edit_notes(&a.c, &r1, "from a");
        edit_notes(&b.c, &r1, "from b, later");
        record::delete(&b.c, &r2).unwrap();
        let r3 = record::create(&a.c, &mileage(&v, "2026-03-01", 3_000)).unwrap().id;
        sync_both(&mut a, &mut b);

        assert_eq!(notes(&a.c, &v), ["", "from b, later"]);
        assert!(record::get(&a.c, crate::domain::parse_id(&r2).unwrap()).is_err());
        assert!(record::get(&b.c, crate::domain::parse_id(&r3).unwrap()).is_ok());
    }

    #[test]
    fn a_winning_record_brings_its_types_and_tracking_event() {
        let dir = tempfile::tempdir().unwrap();
        let mut a = device(dir.path(), "a.db");
        let (v, oil) = car(&a.c);
        let filter = maintenance::list(&a.c, &v).unwrap()[1].id.clone();
        let tyres = items::create(&a.c, &v, &items::tests::input("Winter tyres", Some("Tyres"))).unwrap().id;
        let summer = items::create(&a.c, &v, &items::tests::input("Summer tyres", Some("Tyres"))).unwrap().id;
        let svc = record::create(&a.c, &service(&v, "2026-01-01", 1_000, &[&oil])).unwrap().id;
        let swap = record::create(&a.c, &tracking(&v, "2026-01-02", 1_010, &tyres, TrackingAction::Install)).unwrap().id;
        let mut b = clone(&a, dir.path(), "b.db");

        // b changes which types the service covered and which set was fitted.
        let mut s = record::get(&b.c, crate::domain::parse_id(&svc).unwrap()).unwrap();
        s.type_ids = vec![oil.clone(), filter.clone()];
        record::update(&b.c, &svc, &s.to_input()).unwrap();
        record::update(&b.c, &swap, &tracking(&v, "2026-01-02", 1_010, &summer, TrackingAction::Install)).unwrap();
        sync_both(&mut a, &mut b);

        let got = record::get(&a.c, crate::domain::parse_id(&svc).unwrap()).unwrap();
        let mut types = got.type_ids.clone();
        types.sort();
        let mut want = vec![oil, filter];
        want.sort();
        assert_eq!(types, want);
        let t = record::get(&a.c, crate::domain::parse_id(&swap).unwrap()).unwrap().tracking.unwrap();
        assert_eq!(t.item_id, summer);
    }

    #[test]
    fn fill_ups_expenses_and_repairs_travel_with_their_record() {
        use crate::domain::costs::tests::{expense, fuel};
        use crate::domain::record::{ExpenseCategory, FuelFill};
        let dir = tempfile::tempdir().unwrap();
        let mut a = device(dir.path(), "a.db");
        let (v, _) = car(&a.c);
        let mut b = clone(&a, dir.path(), "b.db");
        let fill = record::create(&a.c, &fuel(&v, "2026-01-01", 1_000, 40, 80_00)).unwrap().id;
        let tax = record::create(&b.c, &expense(&v, "2026-01-02", ExpenseCategory::Tax, 300_00)).unwrap().id;
        let work = record::RepairDetails { title: "Fitted tow bar".into(), work: record::RepairWork::Upgrade };
        let fix = record::create(&a.c, &record::RecordInput {
            kind: record::RecordKind::Repair,
            repair: Some(work.clone()),
            ..crate::domain::record::tests::mileage(&v, "2026-01-03", 1_100)
        })
        .unwrap()
        .id;
        sync_both(&mut a, &mut b);
        assert_eq!(record::get(&b.c, crate::domain::parse_id(&fix).unwrap()).unwrap().repair, Some(work));
        let got = record::get(&b.c, crate::domain::parse_id(&fill).unwrap()).unwrap();
        assert_eq!(got.fuel, Some(FuelFill { quantity_milli: 40_000, full: true, missed: false }));
        let got = record::get(&a.c, crate::domain::parse_id(&tax).unwrap()).unwrap();
        assert_eq!((got.odometer, got.expense_category), (None, Some(ExpenseCategory::Tax)));

        // An edit on b (a partial fill now) replaces the details on a.
        let mut r = record::get(&b.c, crate::domain::parse_id(&fill).unwrap()).unwrap();
        r.fuel = Some(FuelFill { quantity_milli: 20_500, full: false, missed: false });
        record::update(&b.c, &fill, &r.to_input()).unwrap();
        sync_both(&mut a, &mut b);
        let got = record::get(&a.c, crate::domain::parse_id(&fill).unwrap()).unwrap();
        assert_eq!(got.fuel.unwrap().quantity_milli, 20_500);
    }

    #[test]
    fn deleted_parents_come_back_when_used() {
        let dir = tempfile::tempdir().unwrap();
        let mut a = device(dir.path(), "a.db");
        let (v, oil) = car(&a.c);
        let mut b = clone(&a, dir.path(), "b.db");

        // a deletes the vehicle (and with it the oil type) while b logs an oil change.
        vehicle::delete(&a.c, &v).unwrap();
        let svc = record::create(&b.c, &service(&v, "2026-01-01", 1_000, &[&oil])).unwrap().id;
        sync_both(&mut a, &mut b);

        // The service survives on both, and so do its vehicle and type.
        let vehicles: Vec<String> = vehicle::list(&a.c).unwrap().into_iter().map(|v| v.id).collect();
        assert_eq!(vehicles, [v.clone()]);
        let r = record::get(&a.c, crate::domain::parse_id(&svc).unwrap()).unwrap();
        assert_eq!(r.type_ids, [oil.clone()]);
        assert!(maintenance::list(&a.c, &v).unwrap().iter().any(|t| t.id == oil));
    }

    #[test]
    fn equal_versions_converge() {
        let dir = tempfile::tempdir().unwrap();
        let mut a = device(dir.path(), "a.db");
        let (v, _) = car(&a.c);
        let r = record::create(&a.c, &mileage(&v, "2026-01-01", 1_000)).unwrap().id;
        let mut b = clone(&a, dir.path(), "b.db");
        let id = crate::domain::parse_id(&r).unwrap();
        for (c, n) in [(&a.c, "aaa"), (&b.c, "zzz")] {
            c.execute("UPDATE record SET notes = ?2, updated_at = 5 WHERE id = ?1", params![id, n]).unwrap();
        }
        sync_both(&mut a, &mut b);
        assert_eq!(notes(&a.c, &v), ["zzz"]);
    }
}
