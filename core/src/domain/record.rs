//! Records: dated odometer readings, some of them maintenance visits.
//! Every record feeds mileage progress (see `forecast`).

use std::collections::HashSet;

use rusqlite::{Connection, OptionalExtension, Row, params};
use uuid::Uuid;

use crate::clock;
use crate::error::{CoreError, CoreResult, InvalidReason};

use super::date::Date;
use super::{new_id, parse_id, vehicle};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RecordKind {
    /// Just the current odometer.
    Mileage,
    /// One service visit covering one or more maintenance types.
    Maintenance,
    /// A tracked item installed or removed (see `tracking`).
    Tracking,
}

impl RecordKind {
    fn as_str(self) -> &'static str {
        match self {
            Self::Mileage => "mileage",
            Self::Maintenance => "maintenance",
            Self::Tracking => "tracking",
        }
    }

    fn parse(s: &str) -> Self {
        match s {
            "maintenance" => Self::Maintenance,
            "tracking" => Self::Tracking,
            _ => Self::Mileage,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum TrackingAction {
    Install,
    Remove,
}

impl TrackingAction {
    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Self::Install => "install",
            Self::Remove => "remove",
        }
    }

    pub(crate) fn parse(s: &str) -> Self {
        if s == "remove" { Self::Remove } else { Self::Install }
    }
}

/// What a tracking record does.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TrackingEvent {
    pub item_id: String,
    pub action: TrackingAction,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Record {
    pub id: String,
    pub vehicle_id: String,
    pub kind: RecordKind,
    /// `YYYY-MM-DD`.
    pub date: String,
    /// In the vehicle's distance unit.
    pub odometer: i64,
    /// Minor units of the vehicle's currency; not on mileage records.
    pub cost: Option<i64>,
    pub notes: String,
    /// Maintenance types covered, ids of live types only.
    pub type_ids: Vec<String>,
    /// Set on tracking records.
    pub tracking: Option<TrackingEvent>,
}

#[derive(Debug, Clone)]
pub struct RecordInput {
    pub vehicle_id: String,
    pub kind: RecordKind,
    pub date: String,
    pub odometer: i64,
    pub cost: Option<i64>,
    pub notes: String,
    pub type_ids: Vec<String>,
    /// Required for tracking records, refused on others.
    pub tracking: Option<TrackingEvent>,
}

/// A reading that doesn't fit between its neighbours: the closest earlier
/// record shows more, or the closest later one shows less. Saving is still
/// allowed (odometer replaced, typo in an old record); the UI asks first.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct OdometerConflict {
    pub date: String,
    pub odometer: i64,
    /// The neighbour is earlier than the new reading (and shows more).
    pub earlier: bool,
}

const COLS: &str = "id, vehicle_id, kind, date, odometer, cost, notes";

fn from_row(r: &Row) -> rusqlite::Result<Record> {
    Ok(Record {
        id: r.get::<_, Uuid>(0)?.to_string(),
        vehicle_id: r.get::<_, Uuid>(1)?.to_string(),
        kind: RecordKind::parse(&r.get::<_, String>(2)?),
        date: r.get(3)?,
        odometer: r.get(4)?,
        cost: r.get(5)?,
        notes: r.get(6)?,
        type_ids: Vec::new(),
        tracking: None,
    })
}

/// Fills in what the record's kind carries: maintenance types or a tracking event.
fn load_details(conn: &Connection, rec: &mut Record) -> CoreResult<()> {
    match rec.kind {
        RecordKind::Maintenance => load_types(conn, rec),
        RecordKind::Tracking => {
            let id = parse_id(&rec.id)?;
            rec.tracking = conn
                .query_row("SELECT item_id, action FROM tracking_event WHERE record_id = ?1", [id], |r| {
                    Ok(TrackingEvent {
                        item_id: r.get::<_, Uuid>(0)?.to_string(),
                        action: TrackingAction::parse(&r.get::<_, String>(1)?),
                    })
                })
                .optional()?;
            Ok(())
        }
        RecordKind::Mileage => Ok(()),
    }
}

fn load_types(conn: &Connection, rec: &mut Record) -> CoreResult<()> {
    let mut st = conn.prepare_cached(
        "SELECT rm.type_id FROM record_maintenance rm JOIN maintenance_type t ON t.id = rm.type_id
         WHERE rm.record_id = ?1 AND t.deleted = 0 ORDER BY t.sort_order, t.created_at",
    )?;
    let id = parse_id(&rec.id)?;
    rec.type_ids = st
        .query_map([id], |r| Ok(r.get::<_, Uuid>(0)?.to_string()))?
        .collect::<Result<_, _>>()?;
    Ok(())
}

/// A vehicle's records, newest first.
pub fn list(conn: &Connection, vehicle_id: &str) -> CoreResult<Vec<Record>> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let mut st = conn.prepare(&format!(
        "SELECT {COLS} FROM record WHERE vehicle_id = ?1 AND deleted = 0
         ORDER BY date DESC, odometer DESC, created_at DESC"
    ))?;
    let mut rows: Vec<Record> = st.query_map([vehicle], from_row)?.collect::<Result<_, _>>()?;
    for r in &mut rows {
        load_details(conn, r)?;
    }
    Ok(rows)
}

pub fn get(conn: &Connection, id: Uuid) -> CoreResult<Record> {
    let mut rec = conn
        .query_row(&format!("SELECT {COLS} FROM record WHERE id = ?1 AND deleted = 0"), [id], from_row)
        .optional()?
        .ok_or(CoreError::NotFound)?;
    load_details(conn, &mut rec)?;
    Ok(rec)
}

struct Clean {
    vehicle: Uuid,
    date: String,
    notes: String,
    cost: Option<i64>,
    types: Vec<Uuid>,
    tracking: Option<(Uuid, TrackingAction)>,
}

fn clean(conn: &Connection, input: &RecordInput) -> CoreResult<Clean> {
    let vehicle = parse_id(&input.vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let date = Date::parse(input.date.trim())?.to_string();
    if input.odometer < 0 || input.cost.is_some_and(|c| c < 0) {
        return Err(InvalidReason::OutOfRange.into());
    }
    let mut types = Vec::new();
    let mut seen = HashSet::new();
    let mut tracking = None;
    if input.kind != RecordKind::Maintenance && !input.type_ids.is_empty()
        || input.kind != RecordKind::Tracking && input.tracking.is_some()
        || input.kind == RecordKind::Mileage && input.cost.is_some()
    {
        return Err(InvalidReason::OutOfRange.into());
    }
    match input.kind {
        RecordKind::Mileage => {}
        RecordKind::Tracking => {
            let ev = input.tracking.as_ref().ok_or(InvalidReason::TrackedItemRequired)?;
            let item = parse_id(&ev.item_id)?;
            let owner: Option<Uuid> = conn
                .query_row("SELECT vehicle_id FROM tracked_item WHERE id = ?1 AND deleted = 0", [item], |r| r.get(0))
                .optional()?;
            match owner {
                None => return Err(CoreError::NotFound),
                Some(v) if v != vehicle => return Err(InvalidReason::WrongVehicle.into()),
                _ => {}
            }
            tracking = Some((item, ev.action));
        }
        RecordKind::Maintenance => {
            for t in &input.type_ids {
                let id = parse_id(t)?;
                let owner: Option<Uuid> = conn
                    .query_row(
                        "SELECT vehicle_id FROM maintenance_type WHERE id = ?1 AND deleted = 0",
                        [id],
                        |r| r.get(0),
                    )
                    .optional()?;
                match owner {
                    None => return Err(CoreError::NotFound),
                    Some(v) if v != vehicle => return Err(InvalidReason::WrongVehicle.into()),
                    _ => {}
                }
                if seen.insert(id) {
                    types.push(id);
                }
            }
            if types.is_empty() {
                return Err(InvalidReason::MaintenanceTypeRequired.into());
            }
        }
    }
    Ok(Clean { vehicle, date, notes: input.notes.trim().to_string(), cost: input.cost, types, tracking })
}

/// Replaces the record's maintenance types and tracking event.
fn write_details(conn: &Connection, id: Uuid, c: &Clean) -> CoreResult<()> {
    conn.execute("DELETE FROM record_maintenance WHERE record_id = ?1", [id])?;
    for t in &c.types {
        conn.execute("INSERT INTO record_maintenance(record_id, type_id) VALUES (?1, ?2)", params![id, t])?;
    }
    conn.execute("DELETE FROM tracking_event WHERE record_id = ?1", [id])?;
    if let Some((item, action)) = c.tracking {
        conn.execute(
            "INSERT INTO tracking_event(record_id, item_id, action) VALUES (?1, ?2, ?3)",
            params![id, item, action.as_str()],
        )?;
    }
    Ok(())
}

pub fn create(conn: &Connection, input: &RecordInput) -> CoreResult<Record> {
    let c = clean(conn, input)?;
    let id = new_id();
    conn.execute(
        "INSERT INTO record(id, vehicle_id, kind, date, odometer, cost, notes, created_at, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?8)",
        params![id, c.vehicle, input.kind.as_str(), c.date, input.odometer, c.cost, c.notes, clock::now_ms()],
    )?;
    write_details(conn, id, &c)?;
    get(conn, id)
}

/// Kind and vehicle may change too (e.g. a reading turned out to be a service).
pub fn update(conn: &Connection, id: &str, input: &RecordInput) -> CoreResult<Record> {
    let id = parse_id(id)?;
    get(conn, id)?;
    let c = clean(conn, input)?;
    conn.execute(
        "UPDATE record SET vehicle_id = ?2, kind = ?3, date = ?4, odometer = ?5, cost = ?6, notes = ?7,
                           updated_at = ?8
         WHERE id = ?1",
        params![id, c.vehicle, input.kind.as_str(), c.date, input.odometer, c.cost, c.notes, clock::now_ms()],
    )?;
    write_details(conn, id, &c)?;
    get(conn, id)
}

pub fn delete(conn: &Connection, id: &str) -> CoreResult<()> {
    let id = parse_id(id)?;
    get(conn, id)?;
    conn.execute("UPDATE record SET deleted = 1, updated_at = ?2 WHERE id = ?1", params![id, clock::now_ms()])?;
    Ok(())
}

/// Checks a reading against the vehicle's other records; `except` is the
/// record being edited. Same-day records may differ either way.
pub fn odometer_conflict(conn: &Connection, vehicle_id: &str, except: Option<&str>, date: &str, odometer: i64)
    -> CoreResult<Option<OdometerConflict>> {
    let vehicle = parse_id(vehicle_id)?;
    let except = except.map(parse_id).transpose()?;
    let date = Date::parse(date.trim())?.to_string();
    let neighbour = |sql: &str, earlier: bool| -> CoreResult<Option<OdometerConflict>> {
        Ok(conn
            .query_row(sql, params![vehicle, except, date, odometer], |r| {
                Ok(OdometerConflict { date: r.get(0)?, odometer: r.get(1)?, earlier })
            })
            .optional()?)
    };
    if let Some(c) = neighbour(
        "SELECT date, odometer FROM record
         WHERE vehicle_id = ?1 AND deleted = 0 AND (?2 IS NULL OR id <> ?2) AND date < ?3 AND odometer > ?4
         ORDER BY date DESC, odometer DESC LIMIT 1",
        true,
    )? {
        return Ok(Some(c));
    }
    neighbour(
        "SELECT date, odometer FROM record
         WHERE vehicle_id = ?1 AND deleted = 0 AND (?2 IS NULL OR id <> ?2) AND date > ?3 AND odometer < ?4
         ORDER BY date, odometer LIMIT 1",
        false,
    )
}

/// One point of mileage history.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Reading {
    pub date: Date,
    pub odometer: i64,
}

/// All readings of a vehicle, oldest first (input to the forecast).
pub(crate) fn readings(conn: &Connection, vehicle: Uuid) -> CoreResult<Vec<Reading>> {
    let mut st = conn.prepare(
        "SELECT date, odometer FROM record WHERE vehicle_id = ?1 AND deleted = 0 ORDER BY date, odometer",
    )?;
    let rows = st.query_map([vehicle], |r| Ok((r.get::<_, String>(0)?, r.get::<_, i64>(1)?)))?;
    let mut out = Vec::new();
    for row in rows {
        let (d, odometer) = row?;
        out.push(Reading { date: Date::parse(&d)?, odometer });
    }
    Ok(out)
}

/// The latest maintenance record covering each type: type id → reading.
pub(crate) fn last_done(conn: &Connection, vehicle: Uuid) -> CoreResult<std::collections::HashMap<Uuid, Reading>> {
    let mut st = conn.prepare(
        "SELECT rm.type_id, r.date, r.odometer FROM record r JOIN record_maintenance rm ON rm.record_id = r.id
         WHERE r.vehicle_id = ?1 AND r.deleted = 0 AND r.kind = 'maintenance'
         ORDER BY r.date, r.odometer",
    )?;
    let rows = st.query_map([vehicle], |r| Ok((r.get::<_, Uuid>(0)?, r.get::<_, String>(1)?, r.get::<_, i64>(2)?)))?;
    let mut out = std::collections::HashMap::new();
    for row in rows {
        let (t, d, odometer) = row?;
        // Ordered oldest first, so the last insert wins.
        out.insert(t, Reading { date: Date::parse(&d)?, odometer });
    }
    Ok(out)
}

#[cfg(test)]
pub(crate) mod tests {
    use std::collections::HashMap;

    use super::*;
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::{input as vehicle_input, names};
    use crate::domain::{maintenance, vehicle as veh};

    pub fn mileage(vehicle: &str, date: &str, odometer: i64) -> RecordInput {
        RecordInput {
            vehicle_id: vehicle.into(),
            kind: RecordKind::Mileage,
            date: date.into(),
            odometer,
            cost: None,
            notes: String::new(),
            type_ids: Vec::new(),
            tracking: None,
        }
    }

    pub fn tracking(vehicle: &str, date: &str, odometer: i64, item: &str, action: TrackingAction) -> RecordInput {
        RecordInput {
            kind: RecordKind::Tracking,
            tracking: Some(TrackingEvent { item_id: item.into(), action }),
            ..mileage(vehicle, date, odometer)
        }
    }

    pub fn service(vehicle: &str, date: &str, odometer: i64, types: &[&str]) -> RecordInput {
        RecordInput {
            kind: RecordKind::Maintenance,
            cost: Some(150_000),
            type_ids: types.iter().map(|s| s.to_string()).collect(),
            ..mileage(vehicle, date, odometer)
        }
    }

    #[test]
    fn create_list_update_delete() {
        let c = db();
        let v = veh::create(&c, &vehicle_input("A"), &names()).unwrap();
        let types = maintenance::list(&c, &v.id).unwrap();
        let (oil, plugs) = (types[0].id.as_str(), types[4].id.as_str());

        let m = create(&c, &mileage(&v.id, "2026-01-10", 50_000)).unwrap();
        let s = create(&c, &service(&v.id, "2026-03-01", 52_000, &[oil, plugs, oil])).unwrap();
        assert_eq!(s.type_ids, vec![oil.to_string(), plugs.to_string()]);
        assert_eq!(s.cost, Some(150_000));

        let all = list(&c, &v.id).unwrap();
        assert_eq!(all.iter().map(|r| r.id.as_str()).collect::<Vec<_>>(), [s.id.as_str(), m.id.as_str()]);

        let u = update(&c, &m.id, &service(&v.id, "2026-01-10", 50_000, &[plugs])).unwrap();
        assert_eq!((u.kind, u.type_ids.len()), (RecordKind::Maintenance, 1));
        let back = update(&c, &m.id, &mileage(&v.id, "2026-01-10", 50_000)).unwrap();
        assert!(back.type_ids.is_empty());

        delete(&c, &m.id).unwrap();
        assert_eq!(list(&c, &v.id).unwrap().len(), 1);
        // A type in use can't be deleted.
        assert!(matches!(maintenance::delete(&c, plugs), Err(CoreError::Invalid(InvalidReason::InUse))));
    }

    #[test]
    fn validation() {
        let c = db();
        let v = veh::create(&c, &vehicle_input("A"), &names()).unwrap();
        let w = veh::create(&c, &vehicle_input("B"), &names()).unwrap();
        let other = maintenance::list(&c, &w.id).unwrap()[0].id.clone();
        let err = |i: RecordInput| create(&c, &i).unwrap_err();
        assert!(matches!(err(mileage(&v.id, "2026-02-30", 1)), CoreError::Invalid(InvalidReason::InvalidDate)));
        assert!(matches!(err(mileage(&v.id, "2026-02-01", -1)), CoreError::Invalid(InvalidReason::OutOfRange)));
        assert!(matches!(
            err(service(&v.id, "2026-02-01", 1, &[])),
            CoreError::Invalid(InvalidReason::MaintenanceTypeRequired)
        ));
        assert!(matches!(
            err(service(&v.id, "2026-02-01", 1, &[&other])),
            CoreError::Invalid(InvalidReason::WrongVehicle)
        ));
        assert!(matches!(
            err(RecordInput { cost: Some(5), ..mileage(&v.id, "2026-02-01", 1) }),
            CoreError::Invalid(InvalidReason::OutOfRange)
        ));
    }

    #[test]
    fn conflicts() {
        let c = db();
        let v = veh::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let a = create(&c, &mileage(&v.id, "2026-01-01", 10_000)).unwrap();
        create(&c, &mileage(&v.id, "2026-03-01", 12_000)).unwrap();
        let check = |except: Option<&str>, d: &str, o| odometer_conflict(&c, &v.id, except, d, o).unwrap();

        assert_eq!(check(None, "2026-02-01", 11_000), None);
        assert_eq!(check(None, "2026-04-01", 11_000),
                   Some(OdometerConflict { date: "2026-03-01".into(), odometer: 12_000, earlier: true }));
        assert_eq!(check(None, "2025-12-01", 10_500),
                   Some(OdometerConflict { date: "2026-01-01".into(), odometer: 10_000, earlier: false }));
        // Same day either way is fine; the edited record doesn't count.
        assert_eq!(check(None, "2026-01-01", 9_000), None);
        assert_eq!(check(Some(&a.id), "2026-02-15", 9_000), None);
    }
}
