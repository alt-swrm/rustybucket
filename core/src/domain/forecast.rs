//! When each maintenance type is due next.
//!
//! Driving rate: a least-squares line through the readings of the last
//! [`RATE_WINDOW_DAYS`] (seasonal driving averages out over a year), or
//! through all readings when the window holds too few. A type is due at
//! `last odometer + distance interval` or `last date + months`, whichever
//! comes first; the distance is turned into a date with the driving rate.
//!
//! A record without a reading gets one when needed ([`odometer_at`]):
//! interpolated between the readings around its date, or extrapolated at the
//! driving rate beyond them. Estimates never feed the rate.

use rusqlite::Connection;
use uuid::Uuid;

use crate::error::CoreResult;

use super::date::Date;
use super::maintenance::{self, MaintenanceType};
use super::record::{self, Reading};
use super::{parse_id, vehicle};

pub const RATE_WINDOW_DAYS: i64 = 365;
/// Readings must span at least this many days to give a rate.
const MIN_RATE_SPAN_DAYS: i64 = 14;
pub const DUE_SOON_DAYS: i64 = 30;
pub const DUE_SOON_DISTANCE: i64 = 1_000;

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum DueStatus {
    Overdue,
    DueSoon,
    Ok,
    /// Never done and no baseline: the user should say when it was last done.
    Unknown,
}

#[derive(Debug, Clone, PartialEq)]
pub struct DueItem {
    pub type_id: String,
    pub name: String,
    pub interval_distance: Option<i64>,
    pub interval_months: Option<u32>,
    /// When it was last done: the latest maintenance record, else the baseline.
    pub last_date: Option<String>,
    pub last_odometer: Option<i64>,
    /// `last_odometer` was estimated: the record has no reading.
    pub last_odometer_estimated: bool,
    pub from_baseline: bool,
    pub due_odometer: Option<i64>,
    /// `last_date + interval_months`.
    pub due_date_by_time: Option<String>,
    /// When `due_odometer` is reached at the current driving rate.
    pub due_date_by_distance: Option<String>,
    /// The sooner of the two dates.
    pub due_date: Option<String>,
    /// From the estimated current odometer; negative when overdue.
    pub remaining_distance: Option<i64>,
    /// From today to `due_date`; negative when overdue.
    pub remaining_days: Option<i64>,
    pub status: DueStatus,
}

#[derive(Debug, Clone, PartialEq)]
pub struct Forecast {
    pub vehicle_id: String,
    pub latest_date: Option<String>,
    pub latest_odometer: Option<i64>,
    /// Latest reading moved forward to today at the driving rate.
    pub estimated_odometer: Option<i64>,
    /// Distance per day, in the vehicle's unit.
    pub daily_rate: Option<f64>,
    /// Most urgent first.
    pub items: Vec<DueItem>,
}

/// Distance per day through `points` (least squares), if they span enough days.
fn fit(points: &[Reading]) -> Option<f64> {
    let (first, last) = (points.first()?, points.last()?);
    if first.date.days_until(last.date) < MIN_RATE_SPAN_DAYS {
        return None;
    }
    let n = points.len() as f64;
    let x0 = first.date.day_number();
    let xs: Vec<f64> = points.iter().map(|p| (p.date.day_number() - x0) as f64).collect();
    let mean_x = xs.iter().sum::<f64>() / n;
    let mean_y = points.iter().map(|p| p.odometer as f64).sum::<f64>() / n;
    let (mut sxy, mut sxx) = (0.0, 0.0);
    for (x, p) in xs.iter().zip(points) {
        sxy += (x - mean_x) * (p.odometer as f64 - mean_y);
        sxx += (x - mean_x).powi(2);
    }
    (sxx > 0.0).then(|| (sxy / sxx).max(0.0))
}

pub fn daily_rate(readings: &[Reading]) -> Option<f64> {
    let last = readings.last()?;
    let from = last.date.add_days(-RATE_WINDOW_DAYS);
    let start = readings.partition_point(|r| r.date < from);
    fit(&readings[start..]).or_else(|| fit(readings))
}

/// The odometer on `date`, from `readings` (oldest first):
/// - on a reading's date, that reading (the highest of the day);
/// - between two readings, interpolated by days;
/// - after the last, moved forward at the driving rate (the last reading
///   itself without a rate);
/// - before the first, moved back at the driving rate, not below 0 (None
///   without a rate).
pub fn odometer_at(readings: &[Reading], rate: Option<f64>, date: Date) -> Option<i64> {
    let split = readings.partition_point(|r| r.date <= date);
    let before = readings[..split].last();
    let after = readings[split..].first();
    match (before, after) {
        (Some(b), _) if b.date == date => Some(b.odometer),
        (Some(b), Some(a)) => {
            let span = b.date.days_until(a.date) as f64;
            let part = b.date.days_until(date) as f64;
            let gain = (a.odometer - b.odometer).max(0) as f64;
            Some(b.odometer + (gain * part / span).round() as i64)
        }
        (Some(b), None) => {
            let ahead = b.date.days_until(date) as f64;
            Some(b.odometer + rate.map_or(0, |r| (r * ahead).round() as i64))
        }
        (None, Some(a)) => {
            let back = date.days_until(a.date) as f64;
            rate.map(|r| (a.odometer - (r * back).round() as i64).max(0))
        }
        (None, None) => None,
    }
}

/// The odometer of a vehicle on `date` (`YYYY-MM-DD`), estimated from its readings.
pub fn estimate_on(conn: &Connection, vehicle_id: &str, date: &str) -> CoreResult<Option<i64>> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let readings = record::readings(conn, vehicle)?;
    Ok(odometer_at(&readings, daily_rate(&readings), Date::parse(date.trim())?))
}

/// When a type was last done; `odometer` is None when the record had no
/// reading and none could be estimated.
#[derive(Debug, Clone, Copy)]
pub(crate) struct Done {
    pub date: Date,
    pub odometer: Option<i64>,
    pub estimated: bool,
}

fn item(t: &MaintenanceType, last: Option<Done>, baseline: (Option<Date>, Option<i64>),
        rate: Option<f64>, latest: Option<Reading>, estimated: Option<i64>, today: Date) -> DueItem {
    let (last_date, last_odometer, from_baseline, last_estimated) = match last {
        Some(r) => (Some(r.date), r.odometer, false, r.estimated),
        None => (baseline.0, baseline.1, baseline.0.is_some() || baseline.1.is_some(), false),
    };
    let due_odometer = t.interval_distance.zip(last_odometer).map(|(i, o)| o + i);
    let by_time = t.interval_months.zip(last_date).map(|(m, d)| d.add_months(m));
    let by_distance = match (due_odometer, latest, rate) {
        (Some(due), Some(l), Some(rate)) if rate > 0.0 => {
            let days = ((due - l.odometer) as f64 / rate).ceil() as i64;
            Some(l.date.add_days(days.clamp(-36_500, 36_500)))
        }
        _ => None,
    };
    let due_date = match (by_time, by_distance) {
        (Some(a), Some(b)) => Some(a.min(b)),
        (a, b) => a.or(b),
    };
    let remaining_distance = due_odometer.zip(estimated).map(|(due, est)| due - est);
    let remaining_days = due_date.map(|d| today.days_until(d));
    let status = if due_odometer.is_none() && by_time.is_none() {
        DueStatus::Unknown
    } else if remaining_days.is_some_and(|d| d < 0) || remaining_distance.is_some_and(|d| d <= 0) {
        DueStatus::Overdue
    } else if remaining_days.is_some_and(|d| d <= DUE_SOON_DAYS)
        || remaining_distance.is_some_and(|d| d <= DUE_SOON_DISTANCE)
    {
        DueStatus::DueSoon
    } else {
        DueStatus::Ok
    };
    DueItem {
        type_id: t.id.clone(),
        name: t.name.clone(),
        interval_distance: t.interval_distance,
        interval_months: t.interval_months,
        last_date: last_date.map(|d| d.to_string()),
        last_odometer,
        last_odometer_estimated: last_estimated && last_odometer.is_some(),
        from_baseline,
        due_odometer,
        due_date_by_time: by_time.map(|d| d.to_string()),
        due_date_by_distance: by_distance.map(|d| d.to_string()),
        due_date: due_date.map(|d| d.to_string()),
        remaining_distance,
        remaining_days,
        status,
    }
}

/// The forecast for one vehicle as of `today` (`YYYY-MM-DD`, the user's local date).
pub fn forecast(conn: &Connection, vehicle_id: &str, today: &str) -> CoreResult<Forecast> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let today = Date::parse(today)?;
    let readings = record::readings(conn, vehicle)?;
    let latest = readings.iter().copied().max_by_key(|r| (r.date, r.odometer));
    let rate = daily_rate(&readings);
    let estimated = odometer_at(&readings, rate, today);
    let done: std::collections::HashMap<Uuid, Done> = record::last_done(conn, vehicle)?
        .into_iter()
        .map(|(t, (date, odometer))| {
            let odo = odometer.or_else(|| odometer_at(&readings, rate, date));
            (t, Done { date, odometer: odo, estimated: odometer.is_none() })
        })
        .collect();

    let mut items = Vec::new();
    for t in maintenance::list(conn, vehicle_id)? {
        if t.archived {
            continue;
        }
        let id: Uuid = parse_id(&t.id)?;
        let baseline = (t.baseline_date.as_deref().map(Date::parse).transpose()?, t.baseline_odometer);
        let last = done.get(&id).copied();
        items.push(item(&t, last, baseline, rate, latest, estimated, today));
    }
    items.sort_by(|a, b| {
        a.status
            .cmp(&b.status)
            .then_with(|| a.due_date.is_none().cmp(&b.due_date.is_none()))
            .then_with(|| a.due_date.cmp(&b.due_date))
            .then_with(|| a.remaining_distance.cmp(&b.remaining_distance))
            .then_with(|| a.name.cmp(&b.name))
    });
    Ok(Forecast {
        vehicle_id: vehicle_id.to_string(),
        latest_date: latest.map(|l| l.date.to_string()),
        latest_odometer: latest.map(|l| l.odometer),
        estimated_odometer: estimated,
        daily_rate: rate,
        items,
    })
}

#[cfg(test)]
mod tests {
    use std::collections::HashMap;

    use super::*;
    use crate::domain::maintenance::MaintenanceTypeInput;
    use crate::domain::record::tests::{mileage, service};
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::input as vehicle_input;

    fn r(d: &str, o: i64) -> Reading {
        Reading { date: Date::parse(d).unwrap(), odometer: o }
    }

    #[test]
    fn rate_needs_span_and_prefers_last_year() {
        assert_eq!(daily_rate(&[]), None);
        assert_eq!(daily_rate(&[r("2026-01-01", 0), r("2026-01-10", 500)]), None);
        let rate = daily_rate(&[r("2026-01-01", 1_000), r("2026-01-31", 2_500)]).unwrap();
        assert!((rate - 50.0).abs() < 1e-9);
        // Old fast driving falls outside the window.
        let rate = daily_rate(&[
            r("2020-01-01", 0),
            r("2020-06-01", 50_000),
            r("2026-01-01", 100_000),
            r("2026-04-11", 103_000),
        ])
        .unwrap();
        assert!((rate - 30.0).abs() < 1e-9, "{rate}");
        // Never negative, even after an odometer swap.
        assert_eq!(daily_rate(&[r("2026-01-01", 5_000), r("2026-03-01", 100)]), Some(0.0));
    }

    /// Readings from a real service history (dates and odometer only).
    fn passat() -> Vec<Reading> {
        [
            ("2022-09-04", 41_001), ("2022-09-12", 41_375), ("2022-10-02", 42_070), ("2023-08-11", 49_833),
            ("2024-08-12", 57_238), ("2025-05-29", 65_700), ("2025-06-01", 65_754), ("2026-03-15", 69_953),
            ("2026-06-18", 73_645), ("2026-06-24", 73_754), ("2026-10-28", 79_127), ("2026-11-12", 79_583),
        ]
        .into_iter()
        .map(|(d, o)| r(d, o))
        .collect()
    }

    #[test]
    fn odometer_between_readings_is_interpolated() {
        let rs = passat();
        let rate = daily_rate(&rs);
        let at = |d: &str| odometer_at(&rs, rate, Date::parse(d).unwrap());
        // 278 of 313 days from 42 070 to 49 833.
        assert_eq!(at("2023-07-07"), Some(48_965));
        // 77 of 290 days from 57 238 to 65 700.
        assert_eq!(at("2024-10-28"), Some(59_485));
        // A reading's own date gives the reading.
        assert_eq!(at("2023-08-11"), Some(49_833));
        // After the last reading: forward at the driving rate.
        let ahead = at("2026-12-12").unwrap();
        assert!(ahead > 79_583 && ahead < 81_500, "{ahead}");
        // Before the first: back at the rate, never below zero.
        let back = at("2022-08-01").unwrap();
        assert!(back < 41_001 && back > 39_000, "{back}");
        assert_eq!(odometer_at(&rs, rate, Date::parse("1990-01-01").unwrap()), Some(0));
        // No rate: forward stays at the last reading, back is unknown.
        let one = [r("2026-01-01", 1_000)];
        assert_eq!(odometer_at(&one, None, Date::parse("2026-02-01").unwrap()), Some(1_000));
        assert_eq!(odometer_at(&one, None, Date::parse("2025-12-01").unwrap()), None);
        assert_eq!(odometer_at(&[], None, Date::parse("2025-12-01").unwrap()), None);
        // A lower later reading (odometer replaced) doesn't run backwards.
        let swapped = [r("2026-01-01", 90_000), r("2026-01-11", 100)];
        assert_eq!(odometer_at(&swapped, None, Date::parse("2026-01-06").unwrap()), Some(90_000));
    }

    #[test]
    fn service_without_reading_uses_the_estimate() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &std::collections::HashMap::new()).unwrap();
        let oil = maintenance::create(&c, &v.id, &type_input("Oil", Some(15_000), Some(12))).unwrap();
        crate::domain::record::create(&c, &mileage(&v.id, "2026-01-01", 10_000)).unwrap();
        crate::domain::record::create(&c, &mileage(&v.id, "2026-01-31", 13_000)).unwrap();
        let svc = crate::domain::record::create(&c, &crate::domain::record::RecordInput {
            odometer: None,
            ..service(&v.id, "2026-01-11", 0, &[&oil.id])
        })
        .unwrap();
        assert_eq!((svc.odometer, svc.estimated_odometer), (None, Some(11_000)));
        let f = forecast(&c, &v.id, "2026-02-01").unwrap();
        let item = f.items.iter().find(|i| i.type_id == oil.id).unwrap();
        assert_eq!(item.last_odometer, Some(11_000));
        assert!(item.last_odometer_estimated);
        assert_eq!(item.due_odometer, Some(26_000));
        // The estimate isn't a reading: the rate and the latest reading ignore it.
        assert_eq!(f.latest_odometer, Some(13_000));
        assert_eq!(estimate_on(&c, &v.id, "2026-01-21").unwrap(), Some(12_000));
    }

    fn type_input(name: &str, km: Option<i64>, months: Option<u32>) -> MaintenanceTypeInput {
        MaintenanceTypeInput {
            name: name.into(),
            interval_distance: km,
            interval_months: months,
            baseline_date: None,
            baseline_odometer: None,
        }
    }

    #[test]
    fn spark_plugs_whichever_first() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let plugs = maintenance::create(&c, &v.id, &type_input("Plugs", Some(20_000), Some(24))).unwrap();
        let fluid = maintenance::create(&c, &v.id, &type_input("Brake fluid", None, Some(24))).unwrap();
        let wipers = maintenance::create(&c, &v.id, &type_input("Wipers", Some(5_000), None)).unwrap();

        record::create(&c, &service(&v.id, "2026-01-01", 50_000, &[&plugs.id])).unwrap();
        // 1 000 km per 20 days = 50 km/day.
        record::create(&c, &mileage(&v.id, "2026-01-21", 51_000)).unwrap();

        let f = forecast(&c, &v.id, "2026-01-31").unwrap();
        assert!((f.daily_rate.unwrap() - 50.0).abs() < 1e-9);
        assert_eq!(f.estimated_odometer, Some(51_500));

        let p = f.items.iter().find(|i| i.type_id == plugs.id).unwrap();
        assert_eq!(p.due_odometer, Some(70_000));
        assert_eq!(p.due_date_by_time.as_deref(), Some("2028-01-01"));
        // 19 000 km left at 50 km/day from Jan 21 = 380 days.
        assert_eq!(p.due_date_by_distance.as_deref(), Some("2027-02-05"));
        assert_eq!(p.due_date.as_deref(), Some("2027-02-05"));
        assert_eq!(p.remaining_distance, Some(18_500));
        assert_eq!(p.status, DueStatus::Ok);

        // Never done, no baseline.
        let b = f.items.iter().find(|i| i.type_id == fluid.id).unwrap();
        assert_eq!(b.status, DueStatus::Unknown);
        // Unknown sorts last.
        assert_eq!(f.items.last().unwrap().status, DueStatus::Unknown);

        // A baseline fills in the history before the app.
        maintenance::update(&c, &wipers.id, &MaintenanceTypeInput {
            baseline_odometer: Some(47_000),
            ..type_input("Wipers", Some(5_000), None)
        })
        .unwrap();
        maintenance::update(&c, &fluid.id, &MaintenanceTypeInput {
            baseline_date: Some("2024-02-15".into()),
            ..type_input("Brake fluid", None, Some(24))
        })
        .unwrap();
        let f = forecast(&c, &v.id, "2026-01-31").unwrap();
        let w = f.items.iter().find(|i| i.type_id == wipers.id).unwrap();
        assert!(w.from_baseline);
        assert_eq!((w.due_odometer, w.remaining_distance, w.status), (Some(52_000), Some(500), DueStatus::DueSoon));
        let b = f.items.iter().find(|i| i.type_id == fluid.id).unwrap();
        assert_eq!((b.due_date.as_deref(), b.remaining_days, b.status),
                   (Some("2026-02-15"), Some(15), DueStatus::DueSoon));

        // Later: plugs by time, fluid overdue; most urgent first.
        let f = forecast(&c, &v.id, "2026-03-01").unwrap();
        assert_eq!(f.items[0].status, DueStatus::Overdue);
        let b = f.items.iter().find(|i| i.type_id == fluid.id).unwrap();
        assert_eq!(b.status, DueStatus::Overdue);
    }

    #[test]
    fn without_rate_only_time_and_odometer_count() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let oil = maintenance::create(&c, &v.id, &type_input("Oil", Some(10_000), Some(12))).unwrap();
        record::create(&c, &service(&v.id, "2026-01-01", 50_000, &[&oil.id])).unwrap();
        let f = forecast(&c, &v.id, "2026-02-01").unwrap();
        assert_eq!(f.daily_rate, None);
        assert_eq!(f.estimated_odometer, Some(50_000));
        let o = &f.items[0];
        assert_eq!(o.due_date_by_distance, None);
        assert_eq!(o.due_date.as_deref(), Some("2027-01-01"));
        assert_eq!(o.remaining_distance, Some(10_000));
    }
}
