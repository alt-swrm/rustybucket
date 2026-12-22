import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../src/rust/api/maintenance.dart' as maintenance_api;
import '../src/rust/api/record.dart' as record_api;
import '../src/rust/api/report.dart' as report_api;
import '../src/rust/api/tracking.dart' as tracking_api;
import '../src/rust/api/vehicle.dart' as vehicle_api;
import '../src/rust/domain/costs.dart';
import '../src/rust/domain/forecast.dart';
import '../src/rust/domain/fuel.dart';
import '../src/rust/domain/maintenance.dart';
import '../src/rust/domain/record.dart';
import '../src/rust/domain/reminders.dart';
import '../src/rust/domain/tracking.dart';
import '../src/rust/domain/vehicle.dart';
import 'sync_controller.dart';

/// All vehicles, archived last.
final vehiclesProvider = FutureProvider<List<Vehicle>>(
  (ref) => vehicle_api.listVehicles(),
);

/// The vehicle the Records and Reports tabs show: the user's pick while it
/// exists and isn't archived, else the first active vehicle.
final selectedVehicleIdProvider = NotifierProvider<SelectedVehicleId, String?>(
  SelectedVehicleId.new,
);

class SelectedVehicleId extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String id) => state = id;
}

final selectedVehicleProvider = Provider<AsyncValue<Vehicle?>>((ref) {
  final picked = ref.watch(selectedVehicleIdProvider);
  return ref.watch(vehiclesProvider).whenData((all) {
    final active = all.where((v) => !v.archived).toList();
    return active.where((v) => v.id == picked).firstOrNull ??
        active.firstOrNull;
  });
});

final recordsProvider = FutureProvider.family<List<Record>, String>(
  (ref, vehicleId) => record_api.listRecords(vehicleId: vehicleId),
);

final maintenanceTypesProvider =
    FutureProvider.family<List<MaintenanceType>, String>(
      (ref, vehicleId) =>
          maintenance_api.listMaintenanceTypes(vehicleId: vehicleId),
    );

final forecastProvider = FutureProvider.family<Forecast, String>(
  (ref, vehicleId) => maintenance_api.maintenanceForecast(
    vehicleId: vehicleId,
    today: isoDate(DateTime.now()),
  ),
);

final trackedItemsProvider = FutureProvider.family<List<TrackedItem>, String>(
  (ref, vehicleId) => tracking_api.listTrackedItems(vehicleId: vehicleId),
);

final trackingTotalsProvider = FutureProvider.family<List<ItemTotals>, String>(
  (ref, vehicleId) => tracking_api.trackingTotals(
    vehicleId: vehicleId,
    today: isoDate(DateTime.now()),
  ),
);

final fuelStatsProvider = FutureProvider.family<FuelStats, String>(
  (ref, vehicleId) => report_api.fuelStats(vehicleId: vehicleId),
);

final costSummaryProvider = FutureProvider.family<CostSummary, String>(
  (ref, vehicleId) => report_api.costSummary(
    vehicleId: vehicleId,
    today: isoDate(DateTime.now()),
  ),
);

/// The odometer of a vehicle on a date, estimated from its readings.
final odometerEstimateProvider =
    FutureProvider.family<int?, ({String vehicleId, String date})>(
      (ref, key) => record_api.estimateOdometer(
        vehicleId: key.vehicleId,
        date: key.date,
      ),
    );

/// Mileage and maintenance reminders across active vehicles.
final remindersProvider = FutureProvider<Reminders>(
  (ref) => tracking_api.getReminders(today: isoDate(DateTime.now())),
);

/// `YYYY-MM-DD` of a local date, the format the core uses.
String isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}'
    '-${d.day.toString().padLeft(2, '0')}';

DateTime parseIsoDate(String s) => DateTime.parse(s);

/// Everything derived from vehicles, records, types or items.
final List<ProviderOrFamily> _dataProviders = [
  vehiclesProvider,
  recordsProvider,
  maintenanceTypesProvider,
  forecastProvider,
  trackedItemsProvider,
  trackingTotalsProvider,
  fuelStatsProvider,
  costSummaryProvider,
  odometerEstimateProvider,
  remindersProvider,
];

/// After any local change: reload what's derived from the data, and schedule
/// a sync so other devices get the change.
void invalidateData(WidgetRef ref) {
  for (final p in _dataProviders) {
    ref.invalidate(p);
  }
  ref.read(syncProvider.notifier).localChange();
}

/// Reloads after changes that arrived from other devices.
void reloadData(Ref ref) {
  for (final p in _dataProviders) {
    ref.invalidate(p);
  }
}
