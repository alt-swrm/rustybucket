import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../platform/notifications.dart';
import '../src/rust/domain/record.dart';
import '../src/rust/domain/vehicle.dart';
import '../state/data.dart';
import '../state/sync_controller.dart';
import '../state/vault_controller.dart';
import 'errors.dart';
import 'pages/settings_page.dart';
import 'records/record_editor.dart';
import 'records/records_page.dart';
import 'reports/reports_page.dart';
import 'sync/sync_screen.dart';
import 'vehicles/vehicle_editor.dart';

/// Top-level tabs: Records, Reports, Settings. Records and Reports show the
/// vehicle picked in the app bar.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tab = 0;
  late final SyncController _sync = ref.read(syncProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Shown only while unlocked: sync now and periodically until locked.
    _sync.onUnlocked();
  }

  @override
  void dispose() {
    _sync.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final titles = [l.tabRecords, l.tabReports, l.tabSettings];
    final selected = ref.watch(selectedVehicleProvider);
    final vehicle = selected.value;
    final perVehicle = _tab < 2;
    // RustyLocker's change feed brought another device's changes.
    ref.listen(syncProvider.select((s) => s.liveSyncs), (prev, next) {
      if (prev != null && next > prev) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            key: const Key('live_synced'),
            content: Text(l.syncLiveSynced),
          ),
        );
      }
    });
    // Whenever the data behind reminders changes, replace the scheduled ones.
    ref.listen(remindersProvider, (_, next) {
      final r = next.value;
      if (r != null) {
        ReminderNotifications.instance.reschedule(r, l, DateTime.now());
      }
    });

    Widget vehicleBody(Widget Function(Vehicle) build) => switch (selected) {
      AsyncData(value: final v?) => build(v),
      AsyncData() => const _FirstVehicle(),
      AsyncError(:final error) => Center(child: Text(describeError(l, error))),
      _ => const Center(child: CircularProgressIndicator()),
    };

    return Scaffold(
      appBar: AppBar(
        title: perVehicle && vehicle != null
            ? _VehicleSwitcher(selected: vehicle)
            : Text(titles[_tab]),
        actions: [
          IconButton(
            key: const Key('lock_now'),
            tooltip: l.lockNow,
            icon: const Icon(Icons.lock_outline),
            onPressed: () => ref.read(vaultProvider.notifier).lock(),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          vehicleBody((v) => RecordsPage(vehicle: v)),
          vehicleBody((v) => ReportsPage(vehicle: v)),
          const SettingsPage(),
        ],
      ),
      floatingActionButton: _tab == 0 && vehicle != null
          ? _AddRecordButton(vehicle: vehicle)
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.list_alt),
            label: l.tabRecords,
          ),
          NavigationDestination(
            icon: const Icon(Icons.insights),
            label: l.tabReports,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            label: l.tabSettings,
          ),
        ],
      ),
    );
  }
}

/// App bar title: the vehicle's name; a menu when there are several.
class _VehicleSwitcher extends ConsumerWidget {
  const _VehicleSwitcher({required this.selected});

  final Vehicle selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = (ref.watch(vehiclesProvider).value ?? const [])
        .where((v) => !v.archived)
        .toList();
    if (active.length < 2) return Text(selected.name);
    return PopupMenuButton<String>(
      key: const Key('vehicle_switcher'),
      initialValue: selected.id,
      onSelected: ref.read(selectedVehicleIdProvider.notifier).select,
      itemBuilder: (_) => [
        for (final v in active) PopupMenuItem(value: v.id, child: Text(v.name)),
      ],
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(selected.name, overflow: TextOverflow.ellipsis)),
          const Icon(Icons.arrow_drop_down),
        ],
      ),
    );
  }
}

class _AddRecordButton extends StatelessWidget {
  const _AddRecordButton({required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(0, -8),
      menuChildren: [
        MenuItemButton(
          key: const Key('add_mileage'),
          leadingIcon: const Icon(Icons.speed),
          onPressed: () => openRecordEditor(context, vehicle),
          child: Text(l.addMileage),
        ),
        MenuItemButton(
          key: const Key('add_maintenance'),
          leadingIcon: const Icon(Icons.build_outlined),
          onPressed: () =>
              openRecordEditor(context, vehicle, kind: RecordKind.maintenance),
          child: Text(l.addMaintenance),
        ),
        MenuItemButton(
          key: const Key('add_tracking'),
          leadingIcon: const Icon(Icons.swap_horiz),
          onPressed: () =>
              openRecordEditor(context, vehicle, kind: RecordKind.tracking),
          child: Text(l.addTracking),
        ),
        MenuItemButton(
          key: const Key('add_fuel'),
          leadingIcon: const Icon(Icons.local_gas_station_outlined),
          onPressed: () =>
              openRecordEditor(context, vehicle, kind: RecordKind.fuel),
          child: Text(l.addFuel),
        ),
        MenuItemButton(
          key: const Key('add_repair'),
          leadingIcon: const Icon(Icons.handyman_outlined),
          onPressed: () =>
              openRecordEditor(context, vehicle, kind: RecordKind.repair),
          child: Text(l.addRepair),
        ),
        MenuItemButton(
          key: const Key('add_expense'),
          leadingIcon: const Icon(Icons.receipt_long_outlined),
          onPressed: () =>
              openRecordEditor(context, vehicle, kind: RecordKind.expense),
          child: Text(l.addExpense),
        ),
      ],
      builder: (context, menu, _) => FloatingActionButton(
        key: const Key('add_record'),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _FirstVehicle extends StatelessWidget {
  const _FirstVehicle();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.directions_car_outlined,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(l.firstVehicleTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(l.firstVehicleBody, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('first_vehicle'),
              onPressed: () => openVehicleEditor(context),
              icon: const Icon(Icons.add),
              label: Text(l.addVehicle),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              key: const Key('first_join_sync'),
              onPressed: () => openSyncScreen(context, fromOnboarding: true),
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text(l.syncJoinExisting),
            ),
          ],
        ),
      ),
    );
  }
}
