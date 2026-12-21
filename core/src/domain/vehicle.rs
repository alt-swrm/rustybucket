//! Vehicles. Every record and maintenance type belongs to one.

use std::collections::HashMap;

use rusqlite::{Connection, OptionalExtension, Row, params};
use uuid::Uuid;

use crate::clock;
use crate::error::{CoreError, CoreResult, InvalidReason};

use super::{clean_name, clean_opt, maintenance, new_id, parse_id};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DistanceUnit {
    Km,
    Mi,
}

impl DistanceUnit {
    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Self::Km => "km",
            Self::Mi => "mi",
        }
    }

    pub(crate) fn parse(s: &str) -> Self {
        if s == "mi" { Self::Mi } else { Self::Km }
    }
}

/// What fill-ups are measured in.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum FuelUnit {
    Litre,
    /// US gallon.
    Gallon,
    Kwh,
}

impl FuelUnit {
    pub(crate) fn as_str(self) -> &'static str {
        match self {
            Self::Litre => "l",
            Self::Gallon => "gal",
            Self::Kwh => "kwh",
        }
    }

    pub(crate) fn parse(s: &str) -> Self {
        match s {
            "gal" => Self::Gallon,
            "kwh" => Self::Kwh,
            _ => Self::Litre,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Vehicle {
    pub id: String,
    pub name: String,
    pub make: Option<String>,
    pub model: Option<String>,
    pub year: Option<i32>,
    pub plate: Option<String>,
    pub vin: Option<String>,
    pub distance_unit: DistanceUnit,
    pub fuel_unit: FuelUnit,
    /// ISO 4217 code that record costs are in.
    pub currency_code: String,
    pub archived: bool,
}

#[derive(Debug, Clone)]
pub struct VehicleInput {
    pub name: String,
    pub make: Option<String>,
    pub model: Option<String>,
    pub year: Option<i32>,
    pub plate: Option<String>,
    pub vin: Option<String>,
    pub distance_unit: DistanceUnit,
    /// Fixed once the vehicle has fuel records.
    pub fuel_unit: FuelUnit,
    pub currency_code: String,
}

struct Clean {
    name: String,
    make: Option<String>,
    model: Option<String>,
    plate: Option<String>,
    vin: Option<String>,
    currency: String,
}

fn clean(input: &VehicleInput) -> CoreResult<Clean> {
    let currency = input.currency_code.trim().to_ascii_uppercase();
    if currency.len() != 3 || !currency.bytes().all(|b| b.is_ascii_uppercase()) {
        return Err(InvalidReason::InvalidCurrencyCode.into());
    }
    if input.year.is_some_and(|y| !(1886..=9999).contains(&y)) {
        return Err(InvalidReason::OutOfRange.into());
    }
    Ok(Clean {
        name: clean_name(&input.name)?,
        make: clean_opt(input.make.as_deref()),
        model: clean_opt(input.model.as_deref()),
        plate: clean_opt(input.plate.as_deref()),
        vin: clean_opt(input.vin.as_deref()).map(|v| v.to_ascii_uppercase()),
        currency,
    })
}

const COLS: &str = "id, name, make, model, year, plate, vin, distance_unit, currency_code, archived, fuel_unit";

fn from_row(r: &Row) -> rusqlite::Result<Vehicle> {
    Ok(Vehicle {
        id: r.get::<_, Uuid>(0)?.to_string(),
        name: r.get(1)?,
        make: r.get(2)?,
        model: r.get(3)?,
        year: r.get(4)?,
        plate: r.get(5)?,
        vin: r.get(6)?,
        distance_unit: DistanceUnit::parse(&r.get::<_, String>(7)?),
        currency_code: r.get(8)?,
        archived: r.get(9)?,
        fuel_unit: FuelUnit::parse(&r.get::<_, String>(10)?),
    })
}

fn ensure_unique_name(conn: &Connection, name: &str, except: Option<Uuid>) -> CoreResult<()> {
    let taken: bool = conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM vehicle WHERE deleted = 0 AND lower(name) = lower(?1)
                       AND (?2 IS NULL OR id <> ?2))",
        params![name, except],
        |r| r.get(0),
    )?;
    if taken { Err(InvalidReason::DuplicateName.into()) } else { Ok(()) }
}

pub fn list(conn: &Connection) -> CoreResult<Vec<Vehicle>> {
    let mut st = conn.prepare(&format!(
        "SELECT {COLS} FROM vehicle WHERE deleted = 0 ORDER BY archived, sort_order, created_at"
    ))?;
    let rows = st.query_map([], from_row)?.collect::<Result<_, _>>()?;
    Ok(rows)
}

pub fn get(conn: &Connection, id: Uuid) -> CoreResult<Vehicle> {
    conn.query_row(&format!("SELECT {COLS} FROM vehicle WHERE id = ?1 AND deleted = 0"), [id], from_row)
        .optional()?
        .ok_or(CoreError::NotFound)
}

/// Fails with `NotFound` unless the vehicle exists and isn't deleted.
pub(crate) fn require(conn: &Connection, id: Uuid) -> CoreResult<DistanceUnit> {
    conn.query_row("SELECT distance_unit FROM vehicle WHERE id = ?1 AND deleted = 0", [id], |r| {
        r.get::<_, String>(0)
    })
    .optional()?
    .map(|s| DistanceUnit::parse(&s))
    .ok_or(CoreError::NotFound)
}

/// Creates a vehicle with the preset maintenance types. `type_names` maps
/// each preset key to its localized name; presets without one are skipped,
/// so the UI can also leave some out.
pub fn create(conn: &Connection, input: &VehicleInput, type_names: &HashMap<String, String>)
    -> CoreResult<Vehicle> {
    let c = clean(input)?;
    ensure_unique_name(conn, &c.name, None)?;
    let id = new_id();
    let now = clock::now_ms();
    let order: i64 = conn.query_row("SELECT coalesce(max(sort_order), -1) + 1 FROM vehicle", [], |r| r.get(0))?;
    conn.execute(
        "INSERT INTO vehicle(id, name, make, model, year, plate, vin, distance_unit, currency_code,
                             sort_order, created_at, updated_at, fuel_unit)
         VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?11, ?12)",
        params![id, c.name, c.make, c.model, input.year, c.plate, c.vin,
                input.distance_unit.as_str(), c.currency, order, now, input.fuel_unit.as_str()],
    )?;
    maintenance::seed_presets(conn, id, input.distance_unit, type_names)?;
    get(conn, id)
}

/// The distance unit is fixed once a vehicle exists: records and intervals
/// are stored in it. The fuel unit is fixed once there are fill-ups.
pub fn update(conn: &Connection, id: &str, input: &VehicleInput) -> CoreResult<Vehicle> {
    let id = parse_id(id)?;
    let unit = require(conn, id)?;
    if unit != input.distance_unit {
        return Err(InvalidReason::OutOfRange.into());
    }
    if get(conn, id)?.fuel_unit != input.fuel_unit && has_fuel_records(conn, id)? {
        return Err(InvalidReason::FuelUnitInUse.into());
    }
    let c = clean(input)?;
    ensure_unique_name(conn, &c.name, Some(id))?;
    conn.execute(
        "UPDATE vehicle SET name = ?2, make = ?3, model = ?4, year = ?5, plate = ?6, vin = ?7,
                            currency_code = ?8, updated_at = ?9, fuel_unit = ?10
         WHERE id = ?1",
        params![id, c.name, c.make, c.model, input.year, c.plate, c.vin, c.currency, clock::now_ms(),
                input.fuel_unit.as_str()],
    )?;
    get(conn, id)
}

/// Whether the vehicle has live fill-ups (its fuel unit can't change then).
pub fn has_fuel_records(conn: &Connection, id: Uuid) -> CoreResult<bool> {
    Ok(conn.query_row(
        "SELECT EXISTS(SELECT 1 FROM record WHERE vehicle_id = ?1 AND kind = 'fuel' AND deleted = 0)",
        [id],
        |r| r.get(0),
    )?)
}

pub fn set_archived(conn: &Connection, id: &str, archived: bool) -> CoreResult<()> {
    let id = parse_id(id)?;
    require(conn, id)?;
    conn.execute(
        "UPDATE vehicle SET archived = ?2, updated_at = ?3 WHERE id = ?1",
        params![id, archived, clock::now_ms()],
    )?;
    Ok(())
}

/// Soft-deletes the vehicle with its records, maintenance types and tracked items.
pub fn delete(conn: &Connection, id: &str) -> CoreResult<()> {
    let id = parse_id(id)?;
    require(conn, id)?;
    let now = clock::now_ms();
    for table in ["record", "maintenance_type", "tracked_item"] {
        conn.execute(
            &format!("UPDATE {table} SET deleted = 1, updated_at = ?2 WHERE vehicle_id = ?1 AND deleted = 0"),
            params![id, now],
        )?;
    }
    conn.execute("UPDATE vehicle SET deleted = 1, updated_at = ?2 WHERE id = ?1", params![id, now])?;
    Ok(())
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use crate::domain::testutil::db;

    pub fn input(name: &str) -> VehicleInput {
        VehicleInput {
            name: name.into(),
            make: Some(" Skoda ".into()),
            model: Some("".into()),
            year: Some(2018),
            plate: None,
            vin: Some("tmb123".into()),
            distance_unit: DistanceUnit::Km,
            fuel_unit: FuelUnit::Litre,
            currency_code: "uah".into(),
        }
    }

    pub fn names() -> HashMap<String, String> {
        maintenance::presets().iter().map(|p| (p.key.clone(), p.key.clone())).collect()
    }

    #[test]
    fn create_cleans_and_seeds() {
        let c = db();
        let v = create(&c, &input(" Octavia "), &names()).unwrap();
        assert_eq!(v.name, "Octavia");
        assert_eq!(v.make.as_deref(), Some("Skoda"));
        assert_eq!(v.model, None);
        assert_eq!(v.vin.as_deref(), Some("TMB123"));
        assert_eq!(v.currency_code, "UAH");
        let types = maintenance::list(&c, &v.id).unwrap();
        assert_eq!(types.len(), maintenance::presets().len());
        assert_eq!(list(&c).unwrap(), vec![v]);
    }

    #[test]
    fn validation() {
        let c = db();
        create(&c, &input("A"), &HashMap::new()).unwrap();
        let err = |i: VehicleInput| create(&c, &i, &HashMap::new()).unwrap_err();
        assert!(matches!(err(input("a")), CoreError::Invalid(InvalidReason::DuplicateName)));
        assert!(matches!(err(input("  ")), CoreError::Invalid(InvalidReason::EmptyName)));
        assert!(matches!(
            err(VehicleInput { currency_code: "EU".into(), ..input("B") }),
            CoreError::Invalid(InvalidReason::InvalidCurrencyCode)
        ));
        assert!(matches!(
            err(VehicleInput { year: Some(1700), ..input("B") }),
            CoreError::Invalid(InvalidReason::OutOfRange)
        ));
    }

    #[test]
    fn update_keeps_unit_and_delete_cascades() {
        let c = db();
        let v = create(&c, &input("A"), &names()).unwrap();
        let u = update(&c, &v.id, &VehicleInput { plate: Some("AA1234BB".into()), ..input("A2") }).unwrap();
        assert_eq!((u.name.as_str(), u.plate.as_deref()), ("A2", Some("AA1234BB")));
        assert!(update(&c, &v.id, &VehicleInput { distance_unit: DistanceUnit::Mi, ..input("A2") }).is_err());

        set_archived(&c, &v.id, true).unwrap();
        assert!(get(&c, parse_id(&v.id).unwrap()).unwrap().archived);

        delete(&c, &v.id).unwrap();
        assert!(list(&c).unwrap().is_empty());
        assert!(matches!(maintenance::list(&c, &v.id), Err(CoreError::NotFound)));
        // The name is free again.
        create(&c, &input("A2"), &HashMap::new()).unwrap();
    }
}
