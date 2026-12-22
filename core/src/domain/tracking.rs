//! Tracked items (tyre sets, a roof rack): how far and how long each has
//! been on the vehicle, from its install and remove records.
//!
//! Items sharing a slot exclude each other: installing winter tyres takes
//! the summer set off at the same reading. Out-of-order records are read
//! leniently: a second install of an item already on is ignored, as is a
//! removal of one that isn't on.

use std::collections::HashMap;

use rusqlite::{Connection, OptionalExtension, Row, params};
use uuid::Uuid;

use crate::clock;
use crate::error::{CoreError, CoreResult, InvalidReason};

use super::date::Date;
use super::record::{self, TrackingAction};
use super::{clean_name, clean_opt, forecast, new_id, parse_id, vehicle};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TrackedItem {
    pub id: String,
    pub vehicle_id: String,
    pub name: String,
    /// Items with the same slot exclude each other, e.g. "Tyres".
    pub slot: Option<String>,
    /// Distance done before the app, in the vehicle's unit.
    pub initial_distance: i64,
    pub archived: bool,
}

#[derive(Debug, Clone)]
pub struct TrackedItemInput {
    pub name: String,
    pub slot: Option<String>,
    pub initial_distance: i64,
}

/// One stretch on the vehicle.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Span {
    pub start_date: String,
    pub start_odometer: i64,
    /// `None` while still installed.
    pub end_date: Option<String>,
    pub end_odometer: Option<i64>,
    /// For an open span, up to today's estimated odometer.
    pub distance: i64,
    pub days: i64,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ItemTotals {
    pub item: TrackedItem,
    pub installed: bool,
    /// Initial distance plus every span.
    pub total_distance: i64,
    pub total_days: i64,
    /// Newest first.
    pub spans: Vec<Span>,
}

const COLS: &str = "id, vehicle_id, name, slot, initial_distance, archived";

fn from_row(r: &Row) -> rusqlite::Result<TrackedItem> {
    Ok(TrackedItem {
        id: r.get::<_, Uuid>(0)?.to_string(),
        vehicle_id: r.get::<_, Uuid>(1)?.to_string(),
        name: r.get(2)?,
        slot: r.get(3)?,
        initial_distance: r.get(4)?,
        archived: r.get(5)?,
    })
}

fn ensure_unique_name(conn: &Connection, vehicle: Uuid, name: &str, except: Option<Uuid>) -> CoreResult<()> {
    let taken: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM tracked_item
                       WHERE vehicle_id = ?1 AND deleted = 0 AND lower(name) = lower(?2)
                         AND (?3 IS NULL OR id <> ?3))",
        params![vehicle, name, except],
        |r| r.get(0),
    )?;
    if taken { Err(InvalidReason::DuplicateName.into()) } else { Ok(()) }
}

fn clean(input: &TrackedItemInput) -> CoreResult<(String, Option<String>)> {
    if input.initial_distance < 0 {
        return Err(InvalidReason::OutOfRange.into());
    }
    Ok((clean_name(&input.name)?, clean_opt(input.slot.as_deref())))
}

pub fn list(conn: &Connection, vehicle_id: &str) -> CoreResult<Vec<TrackedItem>> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let mut st = conn.prepare(&format!(
        "SELECT {COLS} FROM tracked_item WHERE vehicle_id = ?1 AND deleted = 0
         ORDER BY archived, sort_order, created_at"
    ))?;
    let rows = st.query_map([vehicle], from_row)?.collect::<Result<_, _>>()?;
    Ok(rows)
}

fn get(conn: &Connection, id: Uuid) -> CoreResult<TrackedItem> {
    conn.query_row(&format!("SELECT {COLS} FROM tracked_item WHERE id = ?1 AND deleted = 0"), [id], from_row)
        .optional()?
        .ok_or(CoreError::NotFound)
}

pub fn create(conn: &Connection, vehicle_id: &str, input: &TrackedItemInput) -> CoreResult<TrackedItem> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let (name, slot) = clean(input)?;
    ensure_unique_name(conn, vehicle, &name, None)?;
    let id = new_id();
    let order: i64 = conn.query_row(
        "SELECT coalesce(max(sort_order), -1) + 1 FROM tracked_item WHERE vehicle_id = ?1",
        [vehicle],
        |r| r.get(0),
    )?;
    conn.execute(
        "INSERT INTO tracked_item(id, vehicle_id, name, slot, initial_distance, sort_order, created_at, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?7)",
        params![id, vehicle, name, slot, input.initial_distance, order, clock::now_ms()],
    )?;
    get(conn, id)
}

pub fn update(conn: &Connection, id: &str, input: &TrackedItemInput) -> CoreResult<TrackedItem> {
    let id = parse_id(id)?;
    let current = get(conn, id)?;
    let (name, slot) = clean(input)?;
    ensure_unique_name(conn, parse_id(&current.vehicle_id)?, &name, Some(id))?;
    conn.execute(
        "UPDATE tracked_item SET name = ?2, slot = ?3, initial_distance = ?4, updated_at = ?5 WHERE id = ?1",
        params![id, name, slot, input.initial_distance, clock::now_ms()],
    )?;
    get(conn, id)
}

pub fn set_archived(conn: &Connection, id: &str, archived: bool) -> CoreResult<()> {
    let id = parse_id(id)?;
    get(conn, id)?;
    conn.execute(
        "UPDATE tracked_item SET archived = ?2, updated_at = ?3 WHERE id = ?1",
        params![id, archived, clock::now_ms()],
    )?;
    Ok(())
}

/// Refused while records use it (archive it instead).
pub fn delete(conn: &Connection, id: &str) -> CoreResult<()> {
    let id = parse_id(id)?;
    get(conn, id)?;
    let used: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM tracking_event e JOIN record r ON r.id = e.record_id
                       WHERE e.item_id = ?1 AND r.deleted = 0)",
        [id],
        |r| r.get(0),
    )?;
    if used {
        return Err(InvalidReason::InUse.into());
    }
    conn.execute("UPDATE tracked_item SET deleted = 1, updated_at = ?2 WHERE id = ?1", params![id, clock::now_ms()])?;
    Ok(())
}

/// A point on the odometer and the calendar.
#[derive(Debug, Clone, Copy)]
struct Point {
    date: Date,
    odometer: i64,
}

fn span(start: Point, end: Point, open: bool) -> Span {
    Span {
        start_date: start.date.to_string(),
        start_odometer: start.odometer,
        end_date: (!open).then(|| end.date.to_string()),
        end_odometer: (!open).then_some(end.odometer),
        distance: (end.odometer - start.odometer).max(0),
        days: start.date.days_until(end.date).max(0),
    }
}

/// Totals for every live item of the vehicle as of `today` (`YYYY-MM-DD`).
pub fn totals(conn: &Connection, vehicle_id: &str, today: &str) -> CoreResult<Vec<ItemTotals>> {
    let vehicle = parse_id(vehicle_id)?;
    let today = Date::parse(today)?;
    let items = list(conn, vehicle_id)?;
    let slot_of: HashMap<String, Option<String>> =
        items.iter().map(|i| (i.id.clone(), i.slot.as_ref().map(|s| s.to_lowercase()))).collect();

    let mut st = conn.prepare(
        "SELECT e.item_id, e.action, r.date, r.odometer
         FROM tracking_event e JOIN record r ON r.id = e.record_id JOIN tracked_item t ON t.id = e.item_id
         WHERE r.vehicle_id = ?1 AND r.deleted = 0 AND t.deleted = 0
         ORDER BY r.date, r.odometer, r.created_at",
    )?;
    let events = st
        .query_map([vehicle], |r| {
            Ok((
                r.get::<_, Uuid>(0)?.to_string(),
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, Option<i64>>(3)?,
            ))
        })?
        .collect::<Result<Vec<_>, _>>()?;

    // Events without a reading get the estimate for their date.
    let readings = record::readings(conn, vehicle)?;
    let rate = forecast::daily_rate(&readings);
    let mut open: HashMap<String, Point> = HashMap::new();
    let mut holder: HashMap<String, String> = HashMap::new();
    let mut spans: HashMap<String, Vec<Span>> = HashMap::new();
    for (item, action, date, odometer) in events {
        let date = Date::parse(&date)?;
        let odometer = odometer.or_else(|| forecast::odometer_at(&readings, rate, date)).unwrap_or(0);
        let at = Point { date, odometer };
        let slot = slot_of.get(&item).cloned().flatten();
        match TrackingAction::parse(&action) {
            TrackingAction::Install => {
                if open.contains_key(&item) {
                    continue;
                }
                if let Some(slot) = slot {
                    if let Some(prev) = holder.insert(slot, item.clone()) {
                        if let Some(start) = open.remove(&prev) {
                            spans.entry(prev).or_default().push(span(start, at, false));
                        }
                    }
                }
                open.insert(item, at);
            }
            TrackingAction::Remove => {
                if let Some(start) = open.remove(&item) {
                    spans.entry(item.clone()).or_default().push(span(start, at, false));
                    if let Some(slot) = slot {
                        if holder.get(&slot) == Some(&item) {
                            holder.remove(&slot);
                        }
                    }
                }
            }
        }
    }

    let now_odometer = forecast::odometer_at(&readings, rate, today).unwrap_or(0);
    let mut out = Vec::new();
    for item in items {
        let mut list = spans.remove(&item.id).unwrap_or_default();
        let installed = if let Some(start) = open.remove(&item.id) {
            let end = Point { date: today.max(start.date), odometer: now_odometer.max(start.odometer) };
            list.push(span(start, end, true));
            true
        } else {
            false
        };
        list.reverse();
        out.push(ItemTotals {
            total_distance: item.initial_distance + list.iter().map(|s| s.distance).sum::<i64>(),
            total_days: list.iter().map(|s| s.days).sum(),
            installed,
            spans: list,
            item,
        });
    }
    Ok(out)
}

#[cfg(test)]
pub(crate) mod tests {
    use std::collections::HashMap;

    use super::*;
    use crate::domain::record::TrackingAction::{Install, Remove};
    use crate::domain::record::tests::{mileage, tracking};
    use crate::domain::record::{self, RecordInput};
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::input as vehicle_input;

    pub fn input(name: &str, slot: Option<&str>) -> TrackedItemInput {
        TrackedItemInput { name: name.into(), slot: slot.map(str::to_string), initial_distance: 0 }
    }

    #[test]
    fn items_crud() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let t = create(&c, &v.id, &input(" Winter tyres ", Some(" Tyres "))).unwrap();
        assert_eq!((t.name.as_str(), t.slot.as_deref()), ("Winter tyres", Some("Tyres")));
        assert!(matches!(
            create(&c, &v.id, &input("winter TYRES", None)),
            Err(CoreError::Invalid(InvalidReason::DuplicateName))
        ));
        let u = update(&c, &t.id, &TrackedItemInput { initial_distance: 12_000, ..input("Winter", None) }).unwrap();
        assert_eq!((u.initial_distance, u.slot), (12_000, None));

        record::create(&c, &tracking(&v.id, "2026-01-01", 100, &t.id, Install)).unwrap();
        assert!(matches!(delete(&c, &t.id), Err(CoreError::Invalid(InvalidReason::InUse))));
        set_archived(&c, &t.id, true).unwrap();
        assert!(list(&c, &v.id).unwrap()[0].archived);

        // A tracking record needs an item of the same vehicle.
        let w = vehicle::create(&c, &vehicle_input("B"), &HashMap::new()).unwrap();
        assert!(matches!(
            record::create(&c, &tracking(&w.id, "2026-01-01", 1, &t.id, Install)),
            Err(CoreError::Invalid(InvalidReason::WrongVehicle))
        ));
    }

    #[test]
    fn events_without_reading_use_the_estimate() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let rack = create(&c, &v.id, &input("Roof rack", None)).unwrap();
        record::create(&c, &mileage(&v.id, "2026-01-01", 10_000)).unwrap();
        record::create(&c, &mileage(&v.id, "2026-03-02", 16_000)).unwrap();
        let no_reading = |date: &str, action| RecordInput { odometer: None, ..tracking(&v.id, date, 0, &rack.id, action) };
        record::create(&c, &no_reading("2026-01-11", Install)).unwrap();
        record::create(&c, &no_reading("2026-02-10", Remove)).unwrap();
        let t = totals(&c, &v.id, "2026-03-02").unwrap();
        let s = &t[0].spans[0];
        // 100 km a day between the readings.
        assert_eq!((s.start_odometer, s.end_odometer, s.distance), (11_000, Some(14_000), 3_000));
    }

    #[test]
    fn seasons_swap_tyres_and_rack_on_and_off() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let summer = create(&c, &v.id, &TrackedItemInput { initial_distance: 5_000, ..input("Summer", Some("tyres")) })
            .unwrap();
        let winter = create(&c, &v.id, &input("Winter", Some("Tyres"))).unwrap();
        let rack = create(&c, &v.id, &input("Roof rack", None)).unwrap();
        let add = |d: &str, o: i64, item: &str, a| record::create(&c, &tracking(&v.id, d, o, item, a)).unwrap();

        add("2025-04-01", 10_000, &summer.id, Install);
        add("2025-06-01", 12_000, &rack.id, Install);
        add("2025-06-15", 12_800, &rack.id, Remove);
        // Winter on takes summer off.
        add("2025-11-01", 20_000, &winter.id, Install);
        add("2026-04-01", 25_000, &summer.id, Install);
        // Removing what isn't on is ignored.
        add("2026-04-02", 25_050, &winter.id, Remove);
        // 30 km/day from here: 25 000 on Apr 1 → 26 500 on May 21.
        record::create(&c, &mileage(&v.id, "2026-05-21", 26_500)).unwrap();

        let t = totals(&c, &v.id, "2026-05-21").unwrap();
        let by = |id: &str| t.iter().find(|x| x.item.id == id).unwrap();

        let s = by(&summer.id);
        assert!(s.installed);
        assert_eq!(s.spans.len(), 2);
        assert_eq!(s.spans[0].end_date, None);
        assert_eq!(s.spans[0].distance, 1_500);
        assert_eq!(s.spans[1].distance, 10_000);
        assert_eq!(s.spans[1].end_date.as_deref(), Some("2025-11-01"));
        assert_eq!(s.total_distance, 5_000 + 10_000 + 1_500);
        assert_eq!(s.total_days, 214 + 50);

        let w = by(&winter.id);
        assert!(!w.installed);
        assert_eq!((w.total_distance, w.total_days), (5_000, 151));

        let r = by(&rack.id);
        assert_eq!((r.installed, r.total_distance, r.total_days), (false, 800, 14));
    }
}
