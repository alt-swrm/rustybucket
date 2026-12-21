//! Fuel consumption and spending from fill-ups.
//!
//! Consumption is measured full to full: from one full fill-up to the next,
//! everything put in (partial fills included) was burnt over the distance
//! between them. A fill marked `missed` (earlier fill-ups weren't entered)
//! breaks the chain: the span ending there is unknown and dropped.

use rusqlite::Connection;

use crate::error::CoreResult;

use super::date::Date;
use super::{parse_id, vehicle};

/// One measured full-to-full stretch.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FuelSpan {
    /// The full fill-up the stretch starts at.
    pub from_date: String,
    /// The full fill-up that closes it.
    pub to_date: String,
    pub distance: i64,
    /// Thousandths of the fuel unit put in after `from_date`, up to and
    /// including the closing fill.
    pub quantity_milli: i64,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FuelStats {
    pub fill_count: u32,
    /// Everything put in, measured or not.
    pub total_quantity_milli: i64,
    /// Minor units, over fills that have a cost.
    pub total_cost: i64,
    /// Minor units per whole fuel unit, over fills that have a cost.
    pub average_price: Option<i64>,
    /// Measured stretches, oldest first.
    pub spans: Vec<FuelSpan>,
    /// Sums over `spans`: average consumption = quantity / distance.
    pub measured_distance: i64,
    pub measured_quantity_milli: i64,
}

#[derive(Debug, Clone, Copy)]
pub(crate) struct Fill {
    pub date: Date,
    pub odometer: i64,
    pub quantity_milli: i64,
    pub cost: Option<i64>,
    pub full: bool,
    pub missed: bool,
}

fn fills(conn: &Connection, vehicle: uuid::Uuid) -> CoreResult<Vec<Fill>> {
    let mut st = conn.prepare(
        "SELECT r.date, r.odometer, f.quantity, r.cost, f.full, f.missed
         FROM record r JOIN record_fuel f ON f.record_id = r.id
         WHERE r.vehicle_id = ?1 AND r.deleted = 0 AND r.kind = 'fuel'
         ORDER BY r.date, r.odometer, r.created_at",
    )?;
    let rows = st.query_map([vehicle], |r| {
        Ok((r.get::<_, String>(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?, r.get(5)?))
    })?;
    let mut out = Vec::new();
    for row in rows {
        let (date, odometer, quantity_milli, cost, full, missed) = row?;
        out.push(Fill { date: Date::parse(&date)?, odometer, quantity_milli, cost, full, missed });
    }
    Ok(out)
}

/// Pure part of [`stats`]: `fills` oldest first.
pub(crate) fn compute(fills: &[Fill]) -> FuelStats {
    let mut spans = Vec::new();
    let mut start: Option<&Fill> = None;
    let mut acc = 0;
    for f in fills {
        if f.missed {
            start = None;
        }
        if start.is_some() {
            acc += f.quantity_milli;
        }
        if f.full {
            if let Some(s) = start {
                let distance = f.odometer - s.odometer;
                if distance > 0 {
                    spans.push(FuelSpan {
                        from_date: s.date.to_string(),
                        to_date: f.date.to_string(),
                        distance,
                        quantity_milli: acc,
                    });
                }
            }
            start = Some(f);
            acc = 0;
        }
    }
    let priced: Vec<_> = fills.iter().filter_map(|f| f.cost.map(|c| (c, f.quantity_milli))).collect();
    let total_cost = priced.iter().map(|(c, _)| c).sum();
    let priced_quantity: i64 = priced.iter().map(|(_, q)| q).sum();
    FuelStats {
        fill_count: fills.len() as u32,
        total_quantity_milli: fills.iter().map(|f| f.quantity_milli).sum(),
        total_cost,
        average_price: (priced_quantity > 0)
            .then(|| ((total_cost as i128 * 1000 + priced_quantity as i128 / 2) / priced_quantity as i128) as i64),
        measured_distance: spans.iter().map(|s| s.distance).sum(),
        measured_quantity_milli: spans.iter().map(|s| s.quantity_milli).sum(),
        spans,
    }
}

pub fn stats(conn: &Connection, vehicle_id: &str) -> CoreResult<FuelStats> {
    let vehicle = parse_id(vehicle_id)?;
    vehicle::require(conn, vehicle)?;
    Ok(compute(&fills(conn, vehicle)?))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fill(day: u32, odometer: i64, litres: i64, full: bool) -> Fill {
        Fill {
            date: Date::new(2026, 3, day).unwrap(),
            odometer,
            quantity_milli: litres * 1000,
            cost: Some(litres * 5_500),
            full,
            missed: false,
        }
    }

    #[test]
    fn full_to_full_with_partial_fills() {
        let s = compute(&[
            fill(1, 10_000, 40, true),  // start: its own fuel isn't counted
            fill(5, 10_300, 20, false), // partial
            fill(9, 10_600, 25, true),  // closes: 45 l over 600 km
            fill(20, 11_100, 30, true), // 30 l over 500 km
        ]);
        assert_eq!(s.fill_count, 4);
        assert_eq!(s.total_quantity_milli, 115_000);
        assert_eq!(s.spans.len(), 2);
        assert_eq!(s.spans[0], FuelSpan {
            from_date: "2026-03-01".into(),
            to_date: "2026-03-09".into(),
            distance: 600,
            quantity_milli: 45_000,
        });
        assert_eq!((s.measured_distance, s.measured_quantity_milli), (1_100, 75_000));
        assert_eq!(s.total_cost, 115 * 5_500);
        assert_eq!(s.average_price, Some(5_500));
    }

    #[test]
    fn missed_fill_drops_the_span_it_ends() {
        let s = compute(&[
            fill(1, 10_000, 40, true),
            Fill { missed: true, ..fill(9, 10_900, 30, true) }, // unknown: restarts here
            fill(15, 11_400, 35, true),
        ]);
        assert_eq!(s.spans.len(), 1);
        assert_eq!((s.spans[0].distance, s.spans[0].quantity_milli), (500, 35_000));
    }

    #[test]
    fn nothing_measured_before_a_full_fill() {
        let s = compute(&[fill(1, 10_000, 20, false), fill(5, 10_300, 30, false)]);
        assert!(s.spans.is_empty());
        assert_eq!(s.measured_distance, 0);
        assert_eq!(s.total_quantity_milli, 50_000);
        let unpriced = compute(&[Fill { cost: None, ..fill(1, 10_000, 20, true) }]);
        assert_eq!((unpriced.total_cost, unpriced.average_price), (0, None));
    }
}
