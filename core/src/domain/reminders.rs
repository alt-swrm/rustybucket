//! What to remind the user about: vehicles without a recent reading, and
//! maintenance coming due. The app schedules OS notifications from this
//! while unlocked; the database can't be read while locked.

use rusqlite::Connection;
use uuid::Uuid;

use crate::error::CoreResult;

use super::date::Date;
use super::forecast::{self, DueStatus};
use super::{settings, vehicle};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MileageReminder {
    pub vehicle_id: String,
    pub vehicle_name: String,
    /// The latest record; `None` if the vehicle has none.
    pub last_date: Option<String>,
    /// When a reading becomes due: last record (or vehicle creation) + period.
    pub due_date: String,
    /// True when `due_date` is today or past.
    pub due: bool,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct MaintenanceReminder {
    pub vehicle_id: String,
    pub vehicle_name: String,
    pub type_id: String,
    pub type_name: String,
    pub due_date: String,
    pub status: DueStatus,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Reminders {
    /// Empty when mileage reminders are off.
    pub mileage: Vec<MileageReminder>,
    /// Every dated, non-archived maintenance item of active vehicles.
    pub maintenance: Vec<MaintenanceReminder>,
}

fn created_date(conn: &Connection, vehicle: Uuid) -> CoreResult<Date> {
    let ms: i64 = conn.query_row("SELECT created_at FROM vehicle WHERE id = ?1", [vehicle], |r| r.get(0))?;
    Ok(Date::from_day_number(ms.div_euclid(86_400_000)))
}

pub fn reminders(conn: &Connection, today: &str) -> CoreResult<Reminders> {
    let today_d = Date::parse(today)?;
    let period = settings::mileage_reminder_days(conn)?;
    let mut out = Reminders { mileage: Vec::new(), maintenance: Vec::new() };
    for v in vehicle::list(conn)?.into_iter().filter(|v| !v.archived) {
        let id = super::parse_id(&v.id)?;
        if period > 0 {
            let last: Option<String> = conn.query_row(
                "SELECT max(date) FROM record WHERE vehicle_id = ?1 AND deleted = 0 AND odometer IS NOT NULL",
                [id],
                |r| r.get(0),
            )?;
            let from = match &last {
                Some(d) => Date::parse(d)?,
                None => created_date(conn, id)?,
            };
            let due = from.add_days(period as i64);
            out.mileage.push(MileageReminder {
                vehicle_id: v.id.clone(),
                vehicle_name: v.name.clone(),
                last_date: last,
                due_date: due.to_string(),
                due: due <= today_d,
            });
        }
        for item in forecast::forecast(conn, &v.id, today)?.items {
            if let Some(due_date) = item.due_date {
                out.maintenance.push(MaintenanceReminder {
                    vehicle_id: v.id.clone(),
                    vehicle_name: v.name.clone(),
                    type_id: item.type_id,
                    type_name: item.name,
                    due_date,
                    status: item.status,
                });
            }
        }
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use std::collections::HashMap;

    use super::*;
    use crate::domain::maintenance::{self, MaintenanceTypeInput};
    use crate::domain::record::{self, tests::service};
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::input as vehicle_input;

    #[test]
    fn mileage_and_maintenance() {
        let c = db();
        let v = vehicle::create(&c, &vehicle_input("A"), &HashMap::new()).unwrap();
        let oil = maintenance::create(&c, &v.id, &MaintenanceTypeInput {
            name: "Oil".into(),
            interval_distance: None,
            interval_months: Some(12),
            baseline_date: None,
            baseline_odometer: None,
        })
        .unwrap();
        record::create(&c, &service(&v.id, "2026-01-10", 1_000, &[&oil.id])).unwrap();

        let r = reminders(&c, "2026-02-08").unwrap();
        assert_eq!(r.mileage.len(), 1);
        assert_eq!(r.mileage[0].due_date, "2026-02-09");
        assert!(!r.mileage[0].due);
        assert!(reminders(&c, "2026-02-09").unwrap().mileage[0].due);
        assert_eq!(r.maintenance.len(), 1);
        assert_eq!((r.maintenance[0].due_date.as_str(), r.maintenance[0].status), ("2027-01-10", DueStatus::Ok));

        settings::set_mileage_reminder_days(&c, 0).unwrap();
        assert!(reminders(&c, "2026-03-01").unwrap().mileage.is_empty());
        // Archived vehicles are left out.
        vehicle::set_archived(&c, &v.id, true).unwrap();
        assert!(reminders(&c, "2026-03-01").unwrap().maintenance.is_empty());
    }
}
