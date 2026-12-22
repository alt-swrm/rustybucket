use super::vault::{with_db, with_tx};
use crate::domain::record::{self, OdometerConflict, Record, RecordInput};
use crate::error::CoreResult;

/// Newest first.
pub fn list_records(vehicle_id: String) -> CoreResult<Vec<Record>> {
    with_db(|c| record::list(c, &vehicle_id))
}

pub fn create_record(input: RecordInput) -> CoreResult<Record> {
    with_tx(|tx| record::create(tx, &input))
}

pub fn update_record(id: String, input: RecordInput) -> CoreResult<Record> {
    with_tx(|tx| record::update(tx, &id, &input))
}

pub fn delete_record(id: String) -> CoreResult<()> {
    with_tx(|tx| record::delete(tx, &id))
}

/// Call before saving: a reading that doesn't fit its neighbours should be
/// confirmed by the user. `except` is the record being edited.
pub fn check_odometer(vehicle_id: String, except: Option<String>, date: String, odometer: i64)
    -> CoreResult<Option<OdometerConflict>> {
    with_db(|c| record::odometer_conflict(c, &vehicle_id, except.as_deref(), &date, odometer))
}

/// The vehicle's odometer on `date`, estimated from its readings: what a
/// record left without one counts as.
pub fn estimate_odometer(vehicle_id: String, date: String) -> CoreResult<Option<i64>> {
    with_db(|c| crate::domain::forecast::estimate_on(c, &vehicle_id, &date))
}
