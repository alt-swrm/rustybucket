use super::vault::{with_db, with_tx};
use crate::domain::reminders::{self, Reminders};
use crate::domain::tracking::{self, ItemTotals, TrackedItem, TrackedItemInput};
use crate::error::CoreResult;

pub fn list_tracked_items(vehicle_id: String) -> CoreResult<Vec<TrackedItem>> {
    with_db(|c| tracking::list(c, &vehicle_id))
}

pub fn create_tracked_item(vehicle_id: String, input: TrackedItemInput) -> CoreResult<TrackedItem> {
    with_tx(|tx| tracking::create(tx, &vehicle_id, &input))
}

pub fn update_tracked_item(id: String, input: TrackedItemInput) -> CoreResult<TrackedItem> {
    with_tx(|tx| tracking::update(tx, &id, &input))
}

pub fn set_tracked_item_archived(id: String, archived: bool) -> CoreResult<()> {
    with_tx(|tx| tracking::set_archived(tx, &id, archived))
}

/// Refused with `InUse` while records use the item; archive it instead.
pub fn delete_tracked_item(id: String) -> CoreResult<()> {
    with_tx(|tx| tracking::delete(tx, &id))
}

/// Distance and time per item; `today` is the user's local date.
pub fn tracking_totals(vehicle_id: String, today: String) -> CoreResult<Vec<ItemTotals>> {
    with_db(|c| tracking::totals(c, &vehicle_id, &today))
}

/// Mileage and maintenance reminders for all active vehicles.
pub fn get_reminders(today: String) -> CoreResult<Reminders> {
    with_db(|c| reminders::reminders(c, &today))
}
