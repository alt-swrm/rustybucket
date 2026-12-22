//! Records: dated odometer readings, some of them maintenance visits,
//! tracking events, fill-ups, one-off repairs or expenses. Every record with an odometer
//! reading feeds mileage progress (see `forecast`); only expenses may go
//! without one.

use std::collections::HashSet;

use rusqlite::{Connection, OptionalExtension, Row, params};
use uuid::Uuid;

use crate::clock;
use crate::error::{CoreError, CoreResult, InvalidReason};

use super::date::Date;
use super::{forecast, new_id, parse_id, vehicle};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RecordKind {
    /// Just the current odometer.
    Mileage,
    /// One service visit covering one or more maintenance types.
    Maintenance,
    /// A tracked item installed or removed (see `tracking`).
    Tracking,
    /// A fill-up or charge (see `fuel`).
    Fuel,
    /// Any other cost: insurance, tax, parking…
    Expense,
    /// One-off work: a repair, or equipment fitted that needn't be tracked.
    Repair,
}

impl RecordKind {
    /// Kinds that are themselves readings: they can't go without one.
    /// (Fill-ups measure consumption between real readings.)
    pub fn needs_odometer(self) -> bool {
        matches!(self, Self::Mileage | Self::Fuel)
    }

    /// Kinds where a missing reading is estimated when needed: work done on
    /// the vehicle at some mileage. (An expense isn't tied to the odometer.)
    pub fn estimates_odometer(self) -> bool {
        matches!(self, Self::Maintenance | Self::Tracking | Self::Repair)
    }

    fn as_str(self) -> &'static str {
        match self {
            Self::Mileage => "mileage",
            Self::Maintenance => "maintenance",
            Self::Tracking => "tracking",
            Self::Fuel => "fuel",
            Self::Expense => "expense",
            Self::Repair => "repair",
        }
    }

    pub(crate) fn parse(s: &str) -> Self {
        match s {
            "maintenance" => Self::Maintenance,
            "tracking" => Self::Tracking,
            "fuel" => Self::Fuel,
            "expense" => Self::Expense,
            "repair" => Self::Repair,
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

/// What an expense was for.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub enum ExpenseCategory {
    Insurance,
    Tax,
    Parking,
    Wash,
    Parts,
    Tolls,
    Fines,
    Other,
}

impl ExpenseCategory {
    pub const ALL: [Self; 8] =
        [Self::Insurance, Self::Tax, Self::Parking, Self::Wash, Self::Parts, Self::Tolls, Self::Fines, Self::Other];

    pub fn as_str(self) -> &'static str {
        match self {
            Self::Insurance => "insurance",
            Self::Tax => "tax",
            Self::Parking => "parking",
            Self::Wash => "wash",
            Self::Parts => "parts",
            Self::Tolls => "tolls",
            Self::Fines => "fines",
            Self::Other => "other",
        }
    }

    /// Unknown keys (from a newer version) count as Other.
    pub(crate) fn parse(s: &str) -> Self {
        Self::ALL.into_iter().find(|c| c.as_str() == s).unwrap_or(Self::Other)
    }
}

/// What kind of one-off work.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum RepairWork {
    /// Something broken fixed.
    Repair,
    /// Equipment added (a dashcam, a tow bar).
    Upgrade,
}

impl RepairWork {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Repair => "repair",
            Self::Upgrade => "upgrade",
        }
    }

    pub(crate) fn parse(s: &str) -> Self {
        if s == "upgrade" { Self::Upgrade } else { Self::Repair }
    }
}

/// What a repair record says was done.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RepairDetails {
    /// "Replaced alternator", "Fitted dashcam".
    pub title: String,
    pub work: RepairWork,
}

/// A fill-up or charge.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct FuelFill {
    /// Thousandths of the vehicle's fuel unit (litres, US gallons or kWh).
    pub quantity_milli: i64,
    /// Filled up completely: closes a consumption span.
    pub full: bool,
    /// Fill-ups since the previous record weren't entered, so the span
    /// ending here can't be measured.
    pub missed: bool,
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
    /// In the vehicle's distance unit, as entered. Mileage and fuel records
    /// always have one.
    pub odometer: Option<i64>,
    /// Without `odometer`, on maintenance, tracking and repair records: the
    /// reading estimated from the others for this date (see
    /// [`forecast::odometer_at`]). Changes as readings are added.
    pub estimated_odometer: Option<i64>,
    /// Minor units of the vehicle's currency; not on mileage records.
    pub cost: Option<i64>,
    pub notes: String,
    /// Maintenance types covered, ids of live types only.
    pub type_ids: Vec<String>,
    /// Set on tracking records.
    pub tracking: Option<TrackingEvent>,
    /// Set on fuel records.
    pub fuel: Option<FuelFill>,
    /// Set on expense records.
    pub expense_category: Option<ExpenseCategory>,
    /// Set on repair records.
    pub repair: Option<RepairDetails>,
}

#[derive(Debug, Clone)]
pub struct RecordInput {
    pub vehicle_id: String,
    pub kind: RecordKind,
    pub date: String,
    /// Required on mileage and fuel records; elsewhere left out when unknown.
    pub odometer: Option<i64>,
    pub cost: Option<i64>,
    pub notes: String,
    pub type_ids: Vec<String>,
    /// Required for tracking records, refused on others.
    pub tracking: Option<TrackingEvent>,
    /// Required for fuel records, refused on others.
    pub fuel: Option<FuelFill>,
    /// Required for expense records (which also need a cost), refused on others.
    pub expense_category: Option<ExpenseCategory>,
    /// Required for repair records (with a title), refused on others.
    pub repair: Option<RepairDetails>,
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

impl Record {
    /// The input that would save this record as it is (edit a field, then update).
    #[cfg(test)]
    pub(crate) fn to_input(&self) -> RecordInput {
        RecordInput {
            vehicle_id: self.vehicle_id.clone(),
            kind: self.kind,
            date: self.date.clone(),
            odometer: self.odometer,
            cost: self.cost,
            notes: self.notes.clone(),
            type_ids: self.type_ids.clone(),
            tracking: self.tracking.clone(),
            fuel: self.fuel,
            expense_category: self.expense_category,
            repair: self.repair.clone(),
        }
    }
}

const COLS: &str = "id, vehicle_id, kind, date, odometer, cost, notes";

fn from_row(r: &Row) -> rusqlite::Result<Record> {
    Ok(Record {
        id: r.get::<_, Uuid>(0)?.to_string(),
        vehicle_id: r.get::<_, Uuid>(1)?.to_string(),
        kind: RecordKind::parse(&r.get::<_, String>(2)?),
        date: r.get(3)?,
        odometer: r.get(4)?,
        estimated_odometer: None,
        cost: r.get(5)?,
        notes: r.get(6)?,
        type_ids: Vec::new(),
        tracking: None,
        fuel: None,
        expense_category: None,
        repair: None,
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
        RecordKind::Fuel => {
            let id = parse_id(&rec.id)?;
            rec.fuel = conn
                .query_row("SELECT quantity, full, missed FROM record_fuel WHERE record_id = ?1", [id], |r| {
                    Ok(FuelFill { quantity_milli: r.get(0)?, full: r.get(1)?, missed: r.get(2)? })
                })
                .optional()?;
            Ok(())
        }
        RecordKind::Expense => {
            let id = parse_id(&rec.id)?;
            rec.expense_category = conn
                .query_row("SELECT category FROM record_expense WHERE record_id = ?1", [id], |r| {
                    r.get::<_, String>(0)
                })
                .optional()?
                .map(|c| ExpenseCategory::parse(&c));
            Ok(())
        }
        RecordKind::Repair => {
            let id = parse_id(&rec.id)?;
            rec.repair = conn
                .query_row("SELECT title, work FROM record_repair WHERE record_id = ?1", [id], |r| {
                    Ok(RepairDetails { title: r.get(0)?, work: RepairWork::parse(&r.get::<_, String>(1)?) })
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
    let readings = readings(conn, vehicle)?;
    let rate = forecast::daily_rate(&readings);
    for r in &mut rows {
        load_details(conn, r)?;
        estimate(r, &readings, rate)?;
    }
    Ok(rows)
}

fn estimate(rec: &mut Record, readings: &[Reading], rate: Option<f64>) -> CoreResult<()> {
    if rec.odometer.is_none() && rec.kind.estimates_odometer() {
        rec.estimated_odometer = forecast::odometer_at(readings, rate, Date::parse(&rec.date)?);
    }
    Ok(())
}

pub fn get(conn: &Connection, id: Uuid) -> CoreResult<Record> {
    let mut rec = conn
        .query_row(&format!("SELECT {COLS} FROM record WHERE id = ?1 AND deleted = 0"), [id], from_row)
        .optional()?
        .ok_or(CoreError::NotFound)?;
    load_details(conn, &mut rec)?;
    if rec.odometer.is_none() && rec.kind.estimates_odometer() {
        let readings = readings(conn, parse_id(&rec.vehicle_id)?)?;
        estimate(&mut rec, &readings, forecast::daily_rate(&readings))?;
    }
    Ok(rec)
}

struct Clean {
    vehicle: Uuid,
    date: String,
    notes: String,
    cost: Option<i64>,
    types: Vec<Uuid>,
    tracking: Option<(Uuid, TrackingAction)>,
    fuel: Option<FuelFill>,
    expense: Option<ExpenseCategory>,
    repair: Option<RepairDetails>,
}

fn clean(conn: &Connection, input: &RecordInput) -> CoreResult<Clean> {
    let vehicle = parse_id(&input.vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let date = Date::parse(input.date.trim())?.to_string();
    if input.odometer.is_some_and(|o| o < 0) || input.cost.is_some_and(|c| c < 0) {
        return Err(InvalidReason::OutOfRange.into());
    }
    if input.odometer.is_none() && input.kind.needs_odometer() {
        return Err(InvalidReason::OdometerRequired.into());
    }
    let mut types = Vec::new();
    let mut seen = HashSet::new();
    let mut tracking = None;
    if input.kind != RecordKind::Maintenance && !input.type_ids.is_empty()
        || input.kind != RecordKind::Tracking && input.tracking.is_some()
        || input.kind != RecordKind::Fuel && input.fuel.is_some()
        || input.kind != RecordKind::Expense && input.expense_category.is_some()
        || input.kind != RecordKind::Repair && input.repair.is_some()
        || input.kind == RecordKind::Mileage && input.cost.is_some()
    {
        return Err(InvalidReason::OutOfRange.into());
    }
    let mut fuel = None;
    let mut expense = None;
    let mut repair = None;
    match input.kind {
        RecordKind::Mileage => {}
        RecordKind::Repair => {
            let r = input.repair.as_ref().ok_or(InvalidReason::RepairTitleRequired)?;
            let title = r.title.trim();
            if title.is_empty() {
                return Err(InvalidReason::RepairTitleRequired.into());
            }
            repair = Some(RepairDetails { title: title.to_string(), work: r.work });
        }
        RecordKind::Fuel => {
            let f = input.fuel.ok_or(InvalidReason::FuelQuantityRequired)?;
            if f.quantity_milli <= 0 {
                return Err(InvalidReason::FuelQuantityRequired.into());
            }
            fuel = Some(f);
        }
        RecordKind::Expense => {
            expense = Some(input.expense_category.ok_or(InvalidReason::OutOfRange)?);
            if input.cost.is_none() {
                return Err(InvalidReason::CostRequired.into());
            }
        }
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
    Ok(Clean { vehicle, date, notes: input.notes.trim().to_string(), cost: input.cost, types, tracking, fuel, expense, repair })
}

/// Replaces the record's maintenance types, tracking event, fill-up, expense
/// category and repair details.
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
    conn.execute("DELETE FROM record_fuel WHERE record_id = ?1", [id])?;
    if let Some(f) = c.fuel {
        conn.execute(
            "INSERT INTO record_fuel(record_id, quantity, full, missed) VALUES (?1, ?2, ?3, ?4)",
            params![id, f.quantity_milli, f.full, f.missed],
        )?;
    }
    conn.execute("DELETE FROM record_expense WHERE record_id = ?1", [id])?;
    if let Some(e) = c.expense {
        conn.execute("INSERT INTO record_expense(record_id, category) VALUES (?1, ?2)", params![id, e.as_str()])?;
    }
    conn.execute("DELETE FROM record_repair WHERE record_id = ?1", [id])?;
    if let Some(r) = &c.repair {
        conn.execute(
            "INSERT INTO record_repair(record_id, title, work) VALUES (?1, ?2, ?3)",
            params![id, r.title, r.work.as_str()],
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
        "SELECT date, odometer FROM record WHERE vehicle_id = ?1 AND deleted = 0 AND odometer IS NOT NULL
         ORDER BY date, odometer",
    )?;
    let rows = st.query_map([vehicle], |r| Ok((r.get::<_, String>(0)?, r.get::<_, i64>(1)?)))?;
    let mut out = Vec::new();
    for row in rows {
        let (d, odometer) = row?;
        out.push(Reading { date: Date::parse(&d)?, odometer });
    }
    Ok(out)
}

/// The latest maintenance record covering each type: type id → its date and
/// reading (None when the record has none).
pub(crate) fn last_done(conn: &Connection, vehicle: Uuid)
    -> CoreResult<std::collections::HashMap<Uuid, (Date, Option<i64>)>> {
    let mut st = conn.prepare(
        "SELECT rm.type_id, r.date, r.odometer FROM record r JOIN record_maintenance rm ON rm.record_id = r.id
         WHERE r.vehicle_id = ?1 AND r.deleted = 0 AND r.kind = 'maintenance'
         ORDER BY r.date, r.odometer IS NOT NULL, r.odometer",
    )?;
    let rows = st.query_map([vehicle], |r| {
        Ok((r.get::<_, Uuid>(0)?, r.get::<_, String>(1)?, r.get::<_, Option<i64>>(2)?))
    })?;
    let mut out = std::collections::HashMap::new();
    for row in rows {
        let (t, d, odometer) = row?;
        // Ordered oldest first, so the last insert wins.
        out.insert(t, (Date::parse(&d)?, odometer));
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
            odometer: Some(odometer),
            cost: None,
            notes: String::new(),
            type_ids: Vec::new(),
            tracking: None,
            fuel: None,
            expense_category: None,
            repair: None,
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
    fn fuel_and_expense_records() {
        let c = db();
        let v = veh::create(&c, &vehicle_input("A"), &names()).unwrap();
        let fill = FuelFill { quantity_milli: 42_350, full: true, missed: false };
        let f = create(&c, &RecordInput {
            kind: RecordKind::Fuel,
            cost: Some(2_300_00),
            fuel: Some(fill),
            ..mileage(&v.id, "2026-02-01", 10_000)
        })
        .unwrap();
        assert_eq!(f.fuel, Some(fill));
        let e = create(&c, &RecordInput {
            kind: RecordKind::Expense,
            odometer: None,
            cost: Some(500_00),
            expense_category: Some(ExpenseCategory::Insurance),
            ..mileage(&v.id, "2026-02-02", 0)
        })
        .unwrap();
        assert_eq!((e.odometer, e.expense_category), (None, Some(ExpenseCategory::Insurance)));
        // An expense without a reading doesn't count as one.
        assert_eq!(readings(&c, parse_id(&v.id).unwrap()).unwrap().len(), 1);
        // Turning the fill-up into an expense replaces its details.
        let u = update(&c, &f.id, &RecordInput {
            kind: RecordKind::Expense,
            fuel: None,
            expense_category: Some(ExpenseCategory::Parts),
            ..f.to_input()
        })
        .unwrap();
        assert_eq!((u.fuel, u.expense_category, u.odometer), (None, Some(ExpenseCategory::Parts), Some(10_000)));
        let rows: i64 = c.query_row("SELECT count(*) FROM record_fuel", [], |r| r.get(0)).unwrap();
        assert_eq!(rows, 0);

        // The fuel unit can change until there are fill-ups.
        let mut vi = vehicle_input("A");
        vi.fuel_unit = veh::FuelUnit::Kwh;
        assert_eq!(veh::update(&c, &v.id, &vi).unwrap().fuel_unit, veh::FuelUnit::Kwh);
        create(&c, &RecordInput { kind: RecordKind::Fuel, fuel: Some(fill), ..mileage(&v.id, "2026-03-01", 10_500) })
            .unwrap();
        vi.fuel_unit = veh::FuelUnit::Litre;
        assert!(matches!(veh::update(&c, &v.id, &vi), Err(CoreError::Invalid(InvalidReason::FuelUnitInUse))));
    }

    #[test]
    fn repairs() {
        let c = db();
        let v = veh::create(&c, &vehicle_input("A"), &names()).unwrap();
        let input = |title: &str, work| RecordInput {
            kind: RecordKind::Repair,
            cost: Some(250_00),
            repair: Some(RepairDetails { title: title.into(), work }),
            ..mileage(&v.id, "2026-02-01", 10_000)
        };
        let r = create(&c, &input("  Fitted dashcam ", RepairWork::Upgrade)).unwrap();
        assert_eq!(r.repair, Some(RepairDetails { title: "Fitted dashcam".into(), work: RepairWork::Upgrade }));
        let u = update(&c, &r.id, &input("Replaced alternator", RepairWork::Repair)).unwrap();
        assert_eq!(u.repair.unwrap().work, RepairWork::Repair);
        // Turned into a plain reading, the details go.
        update(&c, &r.id, &mileage(&v.id, "2026-02-01", 10_000)).unwrap();
        let rows: i64 = c.query_row("SELECT count(*) FROM record_repair", [], |r| r.get(0)).unwrap();
        assert_eq!(rows, 0);

        let err = |i: RecordInput| match create(&c, &i).unwrap_err() {
            CoreError::Invalid(r) => r,
            e => panic!("{e:?}"),
        };
        assert_eq!(err(input(" ", RepairWork::Repair)), InvalidReason::RepairTitleRequired);
        assert_eq!(err(RecordInput { repair: None, ..input("x", RepairWork::Repair) }), InvalidReason::RepairTitleRequired);
        assert_eq!(
            err(RecordInput { kind: RecordKind::Expense, ..input("x", RepairWork::Repair) }),
            InvalidReason::OutOfRange
        );
    }

    #[test]
    fn fuel_and_expense_validation() {
        let c = db();
        let v = veh::create(&c, &vehicle_input("A"), &names()).unwrap();
        let err = |i: RecordInput| match create(&c, &i).unwrap_err() {
            CoreError::Invalid(r) => r,
            e => panic!("{e:?}"),
        };
        let base = mileage(&v.id, "2026-02-01", 1);
        let fill = FuelFill { quantity_milli: 1_000, full: false, missed: false };
        assert_eq!(err(RecordInput { kind: RecordKind::Fuel, ..base.clone() }), InvalidReason::FuelQuantityRequired);
        assert_eq!(
            err(RecordInput { kind: RecordKind::Fuel, fuel: Some(FuelFill { quantity_milli: 0, ..fill }), ..base.clone() }),
            InvalidReason::FuelQuantityRequired
        );
        assert_eq!(err(RecordInput { fuel: Some(fill), ..base.clone() }), InvalidReason::OutOfRange);
        assert_eq!(err(RecordInput { odometer: None, ..base.clone() }), InvalidReason::OdometerRequired);
        let expense = RecordInput {
            kind: RecordKind::Expense,
            expense_category: Some(ExpenseCategory::Tax),
            ..base.clone()
        };
        assert_eq!(err(expense.clone()), InvalidReason::CostRequired);
        assert_eq!(
            err(RecordInput { expense_category: None, cost: Some(1), ..expense.clone() }),
            InvalidReason::OutOfRange
        );
        assert_eq!(
            err(RecordInput { kind: RecordKind::Maintenance, cost: Some(1), ..expense }),
            InvalidReason::OutOfRange
        );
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
