use super::vault::with_db;
use crate::domain::costs::{self, CostSummary};
use crate::domain::export::{self, CsvExport, ExportFilter};
use crate::domain::fuel::{self, FuelStats};
use crate::error::CoreResult;

/// Consumption and fuel spending of one vehicle.
pub fn fuel_stats(vehicle_id: String) -> CoreResult<FuelStats> {
    with_db(|c| fuel::stats(c, &vehicle_id))
}

/// Costs per year and category; `today` is the user's local date.
pub fn cost_summary(vehicle_id: String, today: String) -> CoreResult<CostSummary> {
    with_db(|c| costs::summary(c, &vehicle_id, &today))
}

/// Records as CSV text, for the user to save.
pub fn export_csv(filter: ExportFilter) -> CoreResult<CsvExport> {
    with_db(|c| export::records_csv(c, &filter))
}
