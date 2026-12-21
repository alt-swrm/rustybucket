import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/vehicle.dart' as api;
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import 'maintenance_types_screen.dart';
import 'tracked_items_screen.dart';
import 'vehicle_editor.dart';

/// Settings → Vehicles: list, add, edit, archive, delete.
class VehiclesScreen extends ConsumerWidget {
  const VehiclesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final vehicles = ref.watch(vehiclesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.vehicles)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_vehicle'),
        onPressed: () => openVehicleEditor(context),
        icon: const Icon(Icons.add),
        label: Text(l.addVehicle),
      ),
      body: switch (vehicles) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [for (final v in value) _VehicleTile(v)],
        ),
        AsyncError(:final error) => Center(
          child: Text(describeError(l, error)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// "Skoda Octavia · 2018 · AA1234BB"
String vehicleSubtitle(Vehicle v) => [
  [v.make, v.model].whereType<String>().join(' '),
  if (v.year != null) '${v.year}',
  ?v.plate,
].where((s) => s.isNotEmpty).join(' · ');

enum _Action { edit, types, items, archive, delete }

class _VehicleTile extends ConsumerWidget {
  const _VehicleTile(this.v);

  final Vehicle v;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final sub = vehicleSubtitle(v);
    return ListTile(
      leading: Icon(
        Icons.directions_car_outlined,
        color: v.archived ? Theme.of(context).disabledColor : null,
      ),
      title: Text(v.name),
      subtitle: Text(
        [
          sub,
          if (v.archived) l.archived,
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
      onTap: () => openVehicleEditor(context, vehicle: v),
      trailing: PopupMenuButton<_Action>(
        key: Key('vehicle_menu_${v.name}'),
        onSelected: (a) => _act(context, ref, a),
        itemBuilder: (_) => [
          PopupMenuItem(value: _Action.edit, child: Text(l.editVehicle)),
          PopupMenuItem(value: _Action.types, child: Text(l.maintenanceTypes)),
          PopupMenuItem(value: _Action.items, child: Text(l.trackedItems)),
          PopupMenuItem(
            value: _Action.archive,
            child: Text(v.archived ? l.unarchive : l.archive),
          ),
          PopupMenuItem(value: _Action.delete, child: Text(l.delete)),
        ],
      ),
    );
  }

  Future<void> _act(BuildContext context, WidgetRef ref, _Action a) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      switch (a) {
        case _Action.edit:
          await openVehicleEditor(context, vehicle: v);
        case _Action.types:
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => MaintenanceTypesScreen(vehicle: v),
            ),
          );
        case _Action.items:
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => TrackedItemsScreen(vehicle: v),
            ),
          );
        case _Action.archive:
          await api.setVehicleArchived(id: v.id, archived: !v.archived);
          invalidateData(ref);
        case _Action.delete:
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l.deleteNamed(v.name)),
              content: Text(l.deleteVehicleBody),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(l.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(l.delete),
                ),
              ],
            ),
          );
          if (ok != true) return;
          await api.deleteVehicle(id: v.id);
          invalidateData(ref);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(describeError(l, e))));
    }
  }
}
