use std::collections::HashMap;

use super::vault::{with_db, with_tx};
use crate::domain::maintenance::{self, Preset};
use crate::domain::vehicle::{self, Vehicle, VehicleInput};
use crate::error::CoreResult;

pub fn list_vehicles() -> CoreResult<Vec<Vehicle>> {
    with_db(vehicle::list)
}

/// The built-in maintenance types; the UI supplies a localized name per key
/// when creating a vehicle.
#[flutter_rust_bridge::frb(sync)]
pub fn maintenance_presets() -> Vec<Preset> {
    maintenance::presets()
}

pub fn create_vehicle(input: VehicleInput, preset_names: HashMap<String, String>) -> CoreResult<Vehicle> {
    with_tx(|tx| vehicle::create(tx, &input, &preset_names))
}

pub fn update_vehicle(id: String, input: VehicleInput) -> CoreResult<Vehicle> {
    with_tx(|tx| vehicle::update(tx, &id, &input))
}

pub fn set_vehicle_archived(id: String, archived: bool) -> CoreResult<()> {
    with_tx(|tx| vehicle::set_archived(tx, &id, archived))
}

/// Deletes the vehicle with all its records and maintenance types.
pub fn delete_vehicle(id: String) -> CoreResult<()> {
    with_tx(|tx| vehicle::delete(tx, &id))
}
