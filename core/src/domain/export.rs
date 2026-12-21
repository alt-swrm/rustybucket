//! General CSV export of records: one row per record, all kinds in one file
//! with a `type` column. UTF-8 with a byte order mark (so spreadsheet apps
//! detect it), comma-separated, RFC 4180 quoting, ISO dates, amounts as
//! decimals in the vehicle's currency, distances in the vehicle's unit.

use rusqlite::Connection;

use crate::error::CoreResult;

use super::date::Date;
use super::record::{self, RecordKind, TrackingAction};
use super::vehicle::{self, FuelUnit, Vehicle};
use super::{maintenance, parse_id, tracking};

#[derive(Debug, Clone, Default)]
pub struct ExportFilter {
    /// One vehicle, or all (archived included) when None.
    pub vehicle_id: Option<String>,
    /// Inclusive `YYYY-MM-DD` bounds.
    pub from: Option<String>,
    pub to: Option<String>,
    /// Empty: every kind.
    pub kinds: Vec<RecordKind>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CsvExport {
    pub csv: String,
    pub rows: u32,
}

/// `category`: an expense's category, or a repair's kind of work (repair,
/// upgrade). `title`: what a repair was.
const HEADER: [&str; 17] = [
    "vehicle", "date", "type", "odometer", "distance_unit", "cost", "currency", "maintenance", "item",
    "action", "quantity", "fuel_unit", "full_tank", "missed_fills", "category", "title", "notes",
];

/// Quotes when needed. Text starting with `=`, `+`, `-` or `@` gets a
/// leading `'` so spreadsheet apps don't run it as a formula.
fn field(out: &mut String, value: &str, text: bool) {
    let guarded;
    let v = if text && value.starts_with(['=', '+', '-', '@']) {
        guarded = format!("'{value}");
        guarded.as_str()
    } else {
        value
    };
    if v.contains([',', '"', '\n', '\r']) {
        out.push('"');
        out.push_str(&v.replace('"', "\"\""));
        out.push('"');
    } else {
        out.push_str(v);
    }
}

fn row(out: &mut String, cells: &[(String, bool)]) {
    for (i, (v, text)) in cells.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        field(out, v, *text);
    }
    out.push_str("\r\n");
}

/// `12345` → `123.45`.
fn decimal(minor: i64, scale: u32) -> String {
    let p = 10i64.pow(scale);
    let sign = if minor < 0 { "-" } else { "" };
    let m = minor.abs();
    format!("{sign}{}.{:0width$}", m / p, m % p, width = scale as usize)
}

/// Quantity in thousandths, trailing zeros dropped: `40500` → `40.5`.
fn quantity(milli: i64) -> String {
    let s = decimal(milli, 3);
    s.trim_end_matches('0').trim_end_matches('.').to_string()
}

fn kind_str(k: RecordKind) -> &'static str {
    match k {
        RecordKind::Mileage => "mileage",
        RecordKind::Maintenance => "maintenance",
        RecordKind::Tracking => "tracking",
        RecordKind::Fuel => "fuel",
        RecordKind::Expense => "expense",
        RecordKind::Repair => "repair",
    }
}

fn fuel_unit_str(u: FuelUnit) -> &'static str {
    match u {
        FuelUnit::Litre => "l",
        FuelUnit::Gallon => "gal",
        FuelUnit::Kwh => "kWh",
    }
}

pub fn records_csv(conn: &Connection, filter: &ExportFilter) -> CoreResult<CsvExport> {
    let from = filter.from.as_deref().map(|d| Date::parse(d.trim())).transpose()?;
    let to = filter.to.as_deref().map(|d| Date::parse(d.trim())).transpose()?;
    let vehicles: Vec<Vehicle> = match &filter.vehicle_id {
        Some(id) => vec![vehicle::get(conn, parse_id(id)?)?],
        None => vehicle::list(conn)?,
    };
    let mut out = String::from("\u{feff}");
    row(&mut out, &HEADER.map(|h| (h.to_string(), false)));
    let mut rows = 0;
    for v in &vehicles {
        let types: std::collections::HashMap<String, String> =
            maintenance::list(conn, &v.id)?.into_iter().map(|t| (t.id, t.name)).collect();
        let items: std::collections::HashMap<String, String> =
            tracking::list(conn, &v.id)?.into_iter().map(|i| (i.id, i.name)).collect();
        let mut records = record::list(conn, &v.id)?;
        records.reverse(); // oldest first
        for r in records {
            let date = Date::parse(&r.date)?;
            if from.is_some_and(|f| date < f) || to.is_some_and(|t| date > t)
                || !filter.kinds.is_empty() && !filter.kinds.contains(&r.kind)
            {
                continue;
            }
            let names: Vec<&str> = r.type_ids.iter().filter_map(|t| types.get(t).map(String::as_str)).collect();
            let (item, action) = match &r.tracking {
                Some(t) => (
                    items.get(&t.item_id).cloned().unwrap_or_default(),
                    match t.action {
                        TrackingAction::Install => "install",
                        TrackingAction::Remove => "remove",
                    }
                    .to_string(),
                ),
                None => (String::new(), String::new()),
            };
            let yes_no = |b: bool| if b { "yes" } else { "no" }.to_string();
            let fuel = r.fuel;
            let unit = match v.distance_unit {
                vehicle::DistanceUnit::Km => "km",
                vehicle::DistanceUnit::Mi => "mi",
            };
            row(&mut out, &[
                (v.name.clone(), true),
                (r.date.clone(), false),
                (kind_str(r.kind).to_string(), false),
                (r.odometer.map(|o| o.to_string()).unwrap_or_default(), false),
                (r.odometer.map(|_| unit.to_string()).unwrap_or_default(), false),
                (r.cost.map(|c| decimal(c, 2)).unwrap_or_default(), false),
                (r.cost.map(|_| v.currency_code.clone()).unwrap_or_default(), false),
                (names.join("; "), true),
                (item, true),
                (action, false),
                (fuel.map(|f| quantity(f.quantity_milli)).unwrap_or_default(), false),
                (fuel.map(|_| fuel_unit_str(v.fuel_unit).to_string()).unwrap_or_default(), false),
                (fuel.map(|f| yes_no(f.full)).unwrap_or_default(), false),
                (fuel.map(|f| yes_no(f.missed)).unwrap_or_default(), false),
                (
                    r.expense_category
                        .map(|c| c.as_str())
                        .or(r.repair.as_ref().map(|w| w.work.as_str()))
                        .unwrap_or_default()
                        .to_string(),
                    false,
                ),
                (r.repair.as_ref().map(|w| w.title.clone()).unwrap_or_default(), true),
                (r.notes.clone(), true),
            ]);
            rows += 1;
        }
    }
    Ok(CsvExport { csv: out, rows })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::costs::tests::{expense, fuel};
    use crate::domain::record::tests::mileage;
    use crate::domain::record::{ExpenseCategory, RecordInput, create};
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::{input, names};
    use crate::domain::vehicle as veh;

    #[test]
    fn quoting_and_formats() {
        let mut s = String::new();
        row(&mut s, &[
            ("a,b".into(), true),
            ("say \"hi\"".into(), true),
            ("=SUM(A1)".into(), true),
            ("-5".into(), false),
            ("two\nlines".into(), true),
        ]);
        assert_eq!(s, "\"a,b\",\"say \"\"hi\"\"\",'=SUM(A1),-5,\"two\nlines\"\r\n");
        assert_eq!(decimal(12_345, 2), "123.45");
        assert_eq!(decimal(5, 2), "0.05");
        assert_eq!(quantity(40_500), "40.5");
        assert_eq!(quantity(40_000), "40");
        assert_eq!(quantity(1), "0.001");
    }

    #[test]
    fn exports_records_with_filters() {
        let c = db();
        let v = veh::create(&c, &input("Octavia"), &names()).unwrap().id;
        let other = veh::create(&c, &input("Other"), &names()).unwrap().id;
        let oil = crate::domain::maintenance::list(&c, &v).unwrap()[0].clone();
        create(&c, &mileage(&v, "2026-01-05", 10_000)).unwrap();
        create(&c, &RecordInput {
            kind: RecordKind::Maintenance,
            cost: Some(1_500_50),
            notes: "dealer, Kyiv".into(),
            type_ids: vec![oil.id.clone()],
            ..mileage(&v, "2026-02-01", 10_500)
        })
        .unwrap();
        create(&c, &fuel(&v, "2026-03-01", 11_000, 40, 2_200_00)).unwrap();
        create(&c, &expense(&v, "2026-04-01", ExpenseCategory::Tax, 300_00)).unwrap();
        create(&c, &RecordInput {
            kind: RecordKind::Repair,
            cost: Some(250_00),
            repair: Some(crate::domain::record::RepairDetails {
                title: "Fitted dashcam".into(),
                work: crate::domain::record::RepairWork::Upgrade,
            }),
            ..mileage(&v, "2026-04-05", 11_200)
        })
        .unwrap();
        create(&c, &mileage(&other, "2026-02-01", 5)).unwrap();

        let all = records_csv(&c, &ExportFilter::default()).unwrap();
        assert_eq!(all.rows, 6);
        let lines: Vec<&str> = all.csv.split("\r\n").collect();
        assert!(lines[0].starts_with("\u{feff}vehicle,date,type,odometer"));
        assert_eq!(lines[1], "Octavia,2026-01-05,mileage,10000,km,,,,,,,,,,,,");
        assert_eq!(
            lines[2],
            format!("Octavia,2026-02-01,maintenance,10500,km,1500.50,UAH,{},,,,,,,,,\"dealer, Kyiv\"", oil.name)
        );
        assert_eq!(lines[3], "Octavia,2026-03-01,fuel,11000,km,2200.00,UAH,,,,40,l,yes,no,,,");
        assert_eq!(lines[4], "Octavia,2026-04-01,expense,,,300.00,UAH,,,,,,,,tax,,");
        assert_eq!(lines[5], "Octavia,2026-04-05,repair,11200,km,250.00,UAH,,,,,,,,upgrade,Fitted dashcam,");
        assert_eq!(lines[6], "Other,2026-02-01,mileage,5,km,,,,,,,,,,,,");

        let some = records_csv(&c, &ExportFilter {
            vehicle_id: Some(v.clone()),
            from: Some("2026-02-01".into()),
            to: Some("2026-03-31".into()),
            kinds: vec![RecordKind::Fuel, RecordKind::Maintenance],
        })
        .unwrap();
        assert_eq!(some.rows, 2);
    }
}
