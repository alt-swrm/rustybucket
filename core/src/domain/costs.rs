//! What a vehicle costs: totals per year by kind, expenses by category, and
//! cost per distance over its recorded mileage. Amounts are minor units of
//! the vehicle's currency.

use std::collections::BTreeMap;

use rusqlite::Connection;

use crate::error::CoreResult;

use super::date::Date;
use super::record::{self, ExpenseCategory, RecordKind, RepairWork};
use super::{parse_id, vehicle};

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CategoryCost {
    pub category: ExpenseCategory,
    pub amount: i64,
}

#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct CostBreakdown {
    pub maintenance: i64,
    pub fuel: i64,
    /// Costs entered on install/remove records (fitting, storage).
    pub tracking: i64,
    /// One-off work: fixes, and equipment fitted.
    pub repairs: i64,
    pub upgrades: i64,
    /// Non-zero categories, in [`ExpenseCategory::ALL`] order.
    pub expenses: Vec<CategoryCost>,
    pub total: i64,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CostYear {
    pub year: i32,
    pub costs: CostBreakdown,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CostSummary {
    /// Newest first; only years with costs.
    pub years: Vec<CostYear>,
    pub all_time: CostBreakdown,
    /// Records dated within the 365 days up to today.
    pub last_12_months: CostBreakdown,
    /// From the lowest to the highest odometer reading.
    pub distance: i64,
    /// Minor units per 100 distance units over `distance`; None without distance.
    pub cost_per_100: Option<i64>,
    pub fuel_cost_per_100: Option<i64>,
}

#[derive(Default)]
struct Acc {
    maintenance: i64,
    fuel: i64,
    tracking: i64,
    repairs: i64,
    upgrades: i64,
    expenses: BTreeMap<ExpenseCategory, i64>,
}

impl Acc {
    fn add(&mut self, kind: RecordKind, category: Option<ExpenseCategory>, work: Option<RepairWork>, cost: i64) {
        match kind {
            RecordKind::Repair if work == Some(RepairWork::Upgrade) => self.upgrades += cost,
            RecordKind::Repair => self.repairs += cost,
            RecordKind::Maintenance => self.maintenance += cost,
            RecordKind::Fuel => self.fuel += cost,
            RecordKind::Tracking => self.tracking += cost,
            RecordKind::Expense => {
                *self.expenses.entry(category.unwrap_or(ExpenseCategory::Other)).or_default() += cost
            }
            RecordKind::Mileage => {}
        }
    }

    fn finish(&self) -> CostBreakdown {
        let expenses: Vec<_> = ExpenseCategory::ALL
            .into_iter()
            .filter_map(|c| self.expenses.get(&c).filter(|a| **a != 0).map(|a| CategoryCost { category: c, amount: *a }))
            .collect();
        let total = self.maintenance + self.fuel + self.tracking + self.repairs + self.upgrades
            + expenses.iter().map(|e| e.amount).sum::<i64>();
        CostBreakdown {
            maintenance: self.maintenance,
            fuel: self.fuel,
            tracking: self.tracking,
            repairs: self.repairs,
            upgrades: self.upgrades,
            expenses,
            total,
        }
    }
}

fn per_100(amount: i64, distance: i64) -> Option<i64> {
    (distance > 0).then(|| ((amount as i128 * 100 + distance as i128 / 2) / distance as i128) as i64)
}

/// `today` is the user's local date, `YYYY-MM-DD`.
pub fn summary(conn: &Connection, vehicle_id: &str, today: &str) -> CoreResult<CostSummary> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    let since = Date::parse(today)?.add_days(-365);
    let mut st = conn.prepare(
        "SELECT r.date, r.kind, r.cost, e.category, w.work FROM record r
         LEFT JOIN record_expense e ON e.record_id = r.id
         LEFT JOIN record_repair w ON w.record_id = r.id
         WHERE r.vehicle_id = ?1 AND r.deleted = 0 AND r.cost IS NOT NULL",
    )?;
    let rows = st.query_map([vehicle], |r| {
        Ok((
            r.get::<_, String>(0)?,
            r.get::<_, String>(1)?,
            r.get::<_, i64>(2)?,
            r.get::<_, Option<String>>(3)?,
            r.get::<_, Option<String>>(4)?,
        ))
    })?;
    let mut years: BTreeMap<i32, Acc> = BTreeMap::new();
    let mut all = Acc::default();
    let mut recent = Acc::default();
    for row in rows {
        let (date, kind, cost, category, work) = row?;
        let work = work.map(|w| RepairWork::parse(&w));
        let date = Date::parse(&date)?;
        let kind = RecordKind::parse(&kind);
        let category = category.map(|c| ExpenseCategory::parse(&c));
        years.entry(date.year).or_default().add(kind, category, work, cost);
        all.add(kind, category, work, cost);
        if date > since {
            recent.add(kind, category, work, cost);
        }
    }
    let readings = record::readings(conn, vehicle)?;
    let distance = match (readings.iter().map(|r| r.odometer).min(), readings.iter().map(|r| r.odometer).max()) {
        (Some(lo), Some(hi)) => hi - lo,
        _ => 0,
    };
    let all_time = all.finish();
    Ok(CostSummary {
        years: years.iter().rev().map(|(y, a)| CostYear { year: *y, costs: a.finish() }).collect(),
        cost_per_100: per_100(all_time.total, distance),
        fuel_cost_per_100: per_100(all_time.fuel, distance),
        last_12_months: recent.finish(),
        all_time,
        distance,
    })
}

#[cfg(test)]
pub(crate) mod tests {
    use super::*;
    use crate::domain::record::tests::mileage;
    use crate::domain::record::{FuelFill, RecordInput, RepairDetails, create};
    use crate::domain::testutil::db;
    use crate::domain::vehicle::tests::{input, names};
    use crate::domain::{maintenance, vehicle as veh};

    pub fn expense(v: &str, date: &str, category: ExpenseCategory, amount: i64) -> RecordInput {
        RecordInput {
            kind: RecordKind::Expense,
            odometer: None,
            cost: Some(amount),
            expense_category: Some(category),
            ..mileage(v, date, 0)
        }
    }

    pub fn fuel(v: &str, date: &str, odometer: i64, litres: i64, amount: i64) -> RecordInput {
        RecordInput {
            kind: RecordKind::Fuel,
            cost: Some(amount),
            fuel: Some(FuelFill { quantity_milli: litres * 1000, full: true, missed: false }),
            ..mileage(v, date, odometer)
        }
    }

    #[test]
    fn totals_by_year_kind_and_category() {
        let c = db();
        let v = veh::create(&c, &input("Car"), &names()).unwrap().id;
        let oil = maintenance::list(&c, &v).unwrap()[0].id.clone();
        create(&c, &mileage(&v, "2025-01-10", 10_000)).unwrap();
        create(&c, &RecordInput {
            kind: RecordKind::Maintenance,
            cost: Some(150_00),
            type_ids: vec![oil],
            ..mileage(&v, "2025-06-01", 15_000)
        })
        .unwrap();
        create(&c, &expense(&v, "2025-03-01", ExpenseCategory::Insurance, 400_00)).unwrap();
        create(&c, &expense(&v, "2026-03-01", ExpenseCategory::Insurance, 420_00)).unwrap();
        create(&c, &expense(&v, "2026-04-01", ExpenseCategory::Wash, 10_00)).unwrap();
        create(&c, &fuel(&v, "2026-04-02", 20_000, 40, 80_00)).unwrap();
        for (work, amount) in [(RepairWork::Repair, 300_00), (RepairWork::Upgrade, 120_00)] {
            create(&c, &RecordInput {
                kind: RecordKind::Repair,
                cost: Some(amount),
                repair: Some(RepairDetails { title: "x".into(), work }),
                ..mileage(&v, "2025-08-01", 16_000)
            })
            .unwrap();
        }
        let deleted = create(&c, &expense(&v, "2026-04-03", ExpenseCategory::Fines, 99_00)).unwrap();
        crate::domain::record::delete(&c, &deleted.id).unwrap();

        let s = summary(&c, &v, "2026-06-01").unwrap();
        assert_eq!(s.years.iter().map(|y| y.year).collect::<Vec<_>>(), [2026, 2025]);
        let y26 = &s.years[0].costs;
        assert_eq!(y26.fuel, 80_00);
        assert_eq!(y26.expenses, [
            CategoryCost { category: ExpenseCategory::Insurance, amount: 420_00 },
            CategoryCost { category: ExpenseCategory::Wash, amount: 10_00 },
        ]);
        assert_eq!(y26.total, 510_00);
        assert_eq!(s.years[1].costs.total, 970_00);
        assert_eq!(s.years[1].costs.maintenance, 150_00);
        assert_eq!((s.years[1].costs.repairs, s.years[1].costs.upgrades), (300_00, 120_00));
        assert_eq!(s.all_time.total, 1_480_00);
        // 2025-06-01 is exactly 365 days back: outside the window.
        assert_eq!(s.last_12_months.total, 930_00);
        // Expenses without a reading don't stretch the distance.
        assert_eq!(s.distance, 10_000);
        assert_eq!(s.cost_per_100, Some(14_80));
        assert_eq!(s.fuel_cost_per_100, Some(80));
    }

    #[test]
    fn empty_vehicle() {
        let c = db();
        let v = veh::create(&c, &input("Car"), &names()).unwrap().id;
        let s = summary(&c, &v, "2026-06-01").unwrap();
        assert!(s.years.is_empty());
        assert_eq!((s.all_time.total, s.distance, s.cost_per_100), (0, 0, None));
    }
}
