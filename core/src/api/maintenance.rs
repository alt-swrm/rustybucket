use super::vault::{with_db, with_tx};
use crate::domain::forecast::{self, Forecast};
use crate::domain::maintenance::{self, MaintenanceType, MaintenanceTypeInput};
use crate::error::CoreResult;

pub fn list_maintenance_types(vehicle_id: String) -> CoreResult<Vec<MaintenanceType>> {
    with_db(|c| maintenance::list(c, &vehicle_id))
}

pub fn create_maintenance_type(vehicle_id: String, input: MaintenanceTypeInput) -> CoreResult<MaintenanceType> {
    with_tx(|tx| maintenance::create(tx, &vehicle_id, &input))
}

pub fn update_maintenance_type(id: String, input: MaintenanceTypeInput) -> CoreResult<MaintenanceType> {
    with_tx(|tx| maintenance::update(tx, &id, &input))
}

pub fn set_maintenance_type_archived(id: String, archived: bool) -> CoreResult<()> {
    with_tx(|tx| maintenance::set_archived(tx, &id, archived))
}

/// Refused with `InUse` while records use the type; archive it instead.
pub fn delete_maintenance_type(id: String) -> CoreResult<()> {
    with_tx(|tx| maintenance::delete(tx, &id))
}

/// Next maintenance per type; `today` is the user's local date (`YYYY-MM-DD`).
pub fn maintenance_forecast(vehicle_id: String, today: String) -> CoreResult<Forecast> {
    with_db(|c| forecast::forecast(c, &vehicle_id, &today))
}
