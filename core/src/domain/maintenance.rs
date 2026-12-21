//! Maintenance types: what gets serviced on a vehicle and how often.

use std::collections::HashMap;

use rusqlite::{Connection, OptionalExtension, Row, params};
use uuid::Uuid;

use crate::clock;
use crate::error::{CoreError, CoreResult, InvalidReason};

use super::date::Date;
use super::vehicle::{self, DistanceUnit};
use super::{clean_name, new_id, parse_id};

/// A built-in type offered for every new vehicle. Intervals are typical
/// manufacturer values, meant to be adjusted per car.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Preset {
    pub key: String,
    pub interval_km: Option<i64>,
    pub interval_months: Option<u32>,
}

const PRESETS: &[(&str, Option<i64>, Option<u32>)] = &[
    ("engine_oil", Some(10_000), Some(12)),
    ("air_filter", Some(20_000), Some(24)),
    ("cabin_filter", Some(15_000), Some(12)),
    ("fuel_filter", Some(40_000), Some(48)),
    ("spark_plugs", Some(20_000), Some(24)),
    ("brake_fluid", None, Some(24)),
    ("brake_pads", Some(30_000), None),
    ("coolant", Some(60_000), Some(60)),
    ("transmission_fluid", Some(60_000), Some(60)),
    ("timing_belt", Some(90_000), Some(60)),
];

pub fn presets() -> Vec<Preset> {
    PRESETS
        .iter()
        .map(|&(key, km, months)| Preset { key: key.into(), interval_km: km, interval_months: months })
        .collect()
}

/// A preset distance in the vehicle's unit: miles are rounded to 500.
fn preset_distance(km: i64, unit: DistanceUnit) -> i64 {
    match unit {
        DistanceUnit::Km => km,
        DistanceUnit::Mi => (((km as f64 * 0.621_371) / 500.0).round() as i64 * 500).max(500),
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MaintenanceType {
    pub id: String,
    pub vehicle_id: String,
    pub name: String,
    /// Set for seeded presets.
    pub system_key: Option<String>,
    /// In the vehicle's distance unit.
    pub interval_distance: Option<i64>,
    pub interval_months: Option<u32>,
    /// Last done before the first record in the app: `YYYY-MM-DD` and/or odometer.
    pub baseline_date: Option<String>,
    pub baseline_odometer: Option<i64>,
    pub archived: bool,
}

#[derive(Debug, Clone)]
pub struct MaintenanceTypeInput {
    pub name: String,
    pub interval_distance: Option<i64>,
    pub interval_months: Option<u32>,
    pub baseline_date: Option<String>,
    pub baseline_odometer: Option<i64>,
}

const COLS: &str = "id, vehicle_id, name, system_key, interval_distance, interval_months,
                    baseline_date, baseline_odometer, archived";

fn from_row(r: &Row) -> rusqlite::Result<MaintenanceType> {
    Ok(MaintenanceType {
        id: r.get::<_, Uuid>(0)?.to_string(),
        vehicle_id: r.get::<_, Uuid>(1)?.to_string(),
        name: r.get(2)?,
        system_key: r.get(3)?,
        interval_distance: r.get(4)?,
        interval_months: r.get(5)?,
        baseline_date: r.get(6)?,
        baseline_odometer: r.get(7)?,
        archived: r.get(8)?,
    })
}

struct Clean {
    name: String,
    baseline_date: Option<String>,
}

fn clean(input: &MaintenanceTypeInput) -> CoreResult<Clean> {
    if input.interval_distance.is_none() && input.interval_months.is_none() {
        return Err(InvalidReason::IntervalRequired.into());
    }
    let positive = input.interval_distance.is_none_or(|d| d > 0)
        && input.interval_months.is_none_or(|m| (1..=1200).contains(&m))
        && input.baseline_odometer.is_none_or(|o| o >= 0);
    if !positive {
        return Err(InvalidReason::OutOfRange.into());
    }
    let baseline_date = input
        .baseline_date
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(|s| Date::parse(s).map(|d| d.to_string()))
        .transpose()?;
    Ok(Clean { name: clean_name(&input.name)?, baseline_date })
}

fn ensure_unique_name(conn: &Connection, vehicle: Uuid, name: &str, except: Option<Uuid>) -> CoreResult<()> {
    let taken: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM maintenance_type
                       WHERE vehicle_id = ?1 AND deleted = 0 AND lower(name) = lower(?2)
                         AND (?3 IS NULL OR id <> ?3))",
        params![vehicle, name, except],
        |r| r.get(0),
    )?;
    if taken { Err(InvalidReason::DuplicateName.into()) } else { Ok(()) }
}

pub(crate) fn seed_presets(conn: &Connection, vehicle: Uuid, unit: DistanceUnit,
                           names: &HashMap<String, String>) -> CoreResult<()> {
    let now = clock::now_ms();
    for (order, p) in presets().iter().enumerate() {
        let Some(name) = names.get(&p.key).map(|n| n.trim()).filter(|n| !n.is_empty()) else {
            continue;
        };
        conn.execute(
            "INSERT INTO maintenance_type(id, vehicle_id, name, system_key, interval_distance,
                                          interval_months, sort_order, created_at, updated_at)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?8)",
            params![new_id(), vehicle, name, p.key, p.interval_km.map(|km| preset_distance(km, unit)),
                    p.interval_months, order as i64, now],
        )?;
    }
    Ok(())
}

/// Live types of a vehicle, archived last.
pub fn list(conn: &Connection, vehicle_id: &str) -> CoreResult<Vec<MaintenanceType>> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let mut st = conn.prepare(&format!(
        "SELECT {COLS} FROM maintenance_type WHERE vehicle_id = ?1 AND deleted = 0
         ORDER BY archived, sort_order, created_at"
    ))?;
    let rows = st.query_map([vehicle], from_row)?.collect::<Result<_, _>>()?;
    Ok(rows)
}

pub(crate) fn get(conn: &Connection, id: Uuid) -> CoreResult<MaintenanceType> {
    conn.query_row(
        &format!("SELECT {COLS} FROM maintenance_type WHERE id = ?1 AND deleted = 0"),
        [id],
        from_row,
    )
    .optional()?
    .ok_or(CoreError::NotFound)
}

pub fn create(conn: &Connection, vehicle_id: &str, input: &MaintenanceTypeInput) -> CoreResult<MaintenanceType> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let c = clean(input)?;
    ensure_unique_name(conn, vehicle, &c.name, None)?;
    let id = new_id();
    let order: i64 = conn.query_row(
        "SELECT coalesce(max(sort_order), -1) + 1 FROM maintenance_type WHERE vehicle_id = ?1",
        [vehicle],
        |r| r.get(0),
    )?;
    conn.execute(
        "INSERT INTO maintenance_type(id, vehicle_id, name, interval_distance, interval_months,
                                      baseline_date, baseline_odometer, sort_order, created_at, updated_at)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?9)",
        params![id, vehicle, c.name, input.interval_distance, input.interval_months,
                c.baseline_date, input.baseline_odometer, order, clock::now_ms()],
    )?;
    get(conn, id)
}

pub fn update(conn: &Connection, id: &str, input: &MaintenanceTypeInput) -> CoreResult<MaintenanceType> {
    let id = parse_id(id)?;
    let current = get(conn, id)?;
    let vehicle = parse_id(&current.vehicle_id)?;
    let c = clean(input)?;
    ensure_unique_name(conn, vehicle, &c.name, Some(id))?;
    conn.execute(
        "UPDATE maintenance_type SET name = ?2, interval_distance = ?3, interval_months = ?4,
                baseline_date = ?5, baseline_odometer = ?6, updated_at = ?7
         WHERE id = ?1",
        params![id, c.name, input.interval_distance, input.interval_months,
                c.baseline_date, input.baseline_odometer, clock::now_ms()],
    )?;
    get(conn, id)
}

/// Archived types stay on past records but leave the forecast and pickers.
pub fn set_archived(conn: &Connection, id: &str, archived: bool) -> CoreResult<()> {
    let id = parse_id(id)?;
    get(conn, id)?;
    conn.execute(
        "UPDATE maintenance_type SET archived = ?2, updated_at = ?3 WHERE id = ?1",
        params![id, archived, clock::now_ms()],
    )?;
    Ok(())
}

/// Refused while records use it (archive it instead), so history keeps its names.
pub fn delete(conn: &Connection, id: &str) -> CoreResult<()> {
    let id = parse_id(id)?;
    get(conn, id)?;
    let used: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM record_maintenance rm JOIN record r ON r.id = rm.record_id
                       WHERE rm.type_id = ?1 AND r.deleted = 0)",
        [id],
        |r| r.get(0),
    )?;
    if used {
        return Err(InvalidReason::InUse.into());
    }
    conn.execute(
        "UPDATE maintenance_type SET deleted = 1, updated_at = ?2 WHERE id = ?1",
        params![id, clock::now_ms()],
    )?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::input as vehicle_input;

    fn input(name: &str, km: Option<i64>, months: Option<u32>) -> MaintenanceTypeInput {
        MaintenanceTypeInput {
            name: name.into(),
            interval_distance: km,
            interval_months: months,
            baseline_date: None,
            baseline_odometer: None,
        }
    }

    #[test]
    fn presets_in_miles_are_rounded() {
        assert_eq!(preset_distance(10_000, DistanceUnit::Km), 10_000);
        assert_eq!(preset_distance(10_000, DistanceUnit::Mi), 6_000);
        assert_eq!(preset_distance(20_000, DistanceUnit::Mi), 12_500);
        assert_eq!(preset_distance(100, DistanceUnit::Mi), 500);
    }

    #[test]
    fn seeds_only_named_presets() {
        let c = db();
        let names = HashMap::from([("spark_plugs".to_string(), "Свічки".to_string())]);
        let v = vehicle::create(&c, &vehicle_input("A"), &names).unwrap();
        let t = list(&c, &v.id).unwrap();
        assert_eq!(t.len(), 1);
        assert_eq!(t[0].name, "Свічки");
        assert_eq!(t[0].system_key.as_deref(), Some("spark_plugs"));
        assert_eq!((t[0].interval_distance, t[0].interval_months), (Some(20_000), Some(24)));
    }

    #[test]
    fn create_update_validate() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let t = create(&c, &v.id, &input(" Wipers ", None, Some(12))).unwrap();
        assert_eq!(t.name, "Wipers");

        let err = |i| create(&c, &v.id, &i).unwrap_err();
        assert!(matches!(err(input("x", None, None)), CoreError::Invalid(InvalidReason::IntervalRequired)));
        assert!(matches!(err(input("x", Some(0), None)), CoreError::Invalid(InvalidReason::OutOfRange)));
        assert!(matches!(err(input("wipers", Some(5), None)), CoreError::Invalid(InvalidReason::DuplicateName)));
        let bad_date = MaintenanceTypeInput { baseline_date: Some("2024-02-30".into()), ..input("y", Some(1), None) };
        assert!(matches!(err(bad_date), CoreError::Invalid(InvalidReason::InvalidDate)));

        let u = update(&c, &t.id, &MaintenanceTypeInput {
            baseline_date: Some("2025-05-01".into()),
            baseline_odometer: Some(80_000),
            ..input("Wipers", Some(15_000), Some(12))
        })
        .unwrap();
        assert_eq!(u.baseline_date.as_deref(), Some("2025-05-01"));
        assert_eq!(u.interval_distance, Some(15_000));

        delete(&c, &t.id).unwrap();
        assert!(list(&c, &v.id).unwrap().is_empty());
    }
}
