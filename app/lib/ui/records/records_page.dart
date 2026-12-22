import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/domain/record.dart';
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';
import 'record_editor.dart';

/// The selected vehicle's records, newest first.
class RecordsPage extends ConsumerWidget {
  const RecordsPage({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final records = ref.watch(recordsProvider(vehicle.id));
    final types = <String, String>{
      for (final t
          in ref.watch(maintenanceTypesProvider(vehicle.id)).value ?? const [])
        t.id: t.name,
    };
    final items = <String, String>{
      for (final t
          in ref.watch(trackedItemsProvider(vehicle.id)).value ?? const [])
        t.id: t.name,
    };
    final reminder = ref
        .watch(remindersProvider)
        .value
        ?.mileage
        .where((m) => m.vehicleId == vehicle.id && m.due)
        .firstOrNull;
    final list = switch (records) {
      AsyncData(:final value) when value.isEmpty => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(l.noRecords, textAlign: TextAlign.center),
        ),
      ),
      AsyncData(:final value) => ListView.separated(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: value.length,
        separatorBuilder: (_, _) => const Divider(height: 1),
        itemBuilder: (context, i) => _RecordTile(
          vehicle: vehicle,
          record: value[i],
          typeNames: types,
          itemNames: items,
        ),
      ),
      AsyncError(:final error) => Center(child: Text(describeError(l, error))),
      _ => const Center(child: CircularProgressIndicator()),
    };
    if (reminder == null) return list;
    return Column(
      children: [
        _MileageBanner(vehicle: vehicle, lastDate: reminder.lastDate),
        Expanded(child: list),
      ],
    );
  }
}

/// Shown while the vehicle's mileage reminder is due.
class _MileageBanner extends StatelessWidget {
  const _MileageBanner({required this.vehicle, required this.lastDate});

  final Vehicle vehicle;
  final String? lastDate;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const Key('mileage_banner'),
      color: scheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.speed, color: scheme.onSecondaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                lastDate == null
                    ? l.mileageReminderNever
                    : l.mileageReminderBanner(formatDate(context, lastDate!)),
                style: TextStyle(color: scheme.onSecondaryContainer),
              ),
            ),
            TextButton(
              onPressed: () => openRecordEditor(context, vehicle),
              child: Text(l.addMileage),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.vehicle,
    required this.record,
    required this.typeNames,
    required this.itemNames,
  });

  final Vehicle vehicle;
  final Record record;
  final Map<String, String> typeNames;
  final Map<String, String> itemNames;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = record;
    final unit = unitLabel(l, vehicle.distanceUnit);
    final odo = r.odometer != null
        ? '${formatInt(context, r.odometer!)} $unit'
        : r.estimatedOdometer != null
        ? '≈ ${formatInt(context, r.estimatedOdometer!)} $unit'
        : null;
    final fuel = r.fuel;
    final ev = r.tracking;
    final title = switch (r.kind) {
      RecordKind.maintenance =>
        r.typeIds.map((id) => typeNames[id] ?? '?').join(', '),
      RecordKind.tracking when ev != null =>
        ev.action == TrackingAction.install
            ? l.trackingInstalled(itemNames[ev.itemId] ?? '?')
            : l.trackingRemoved(itemNames[ev.itemId] ?? '?'),
      RecordKind.fuel when fuel != null => [
        '${formatQuantity(context, fuel.quantityMilli)} '
            '${fuelUnitLabel(l, vehicle.fuelUnit)}',
        if (!fuel.full) l.fuelPartial,
      ].join(' · '),
      RecordKind.repair when r.repair != null => r.repair!.title,
      RecordKind.expense when r.expenseCategory != null =>
        expenseCategoryLabel(l, r.expenseCategory!),
      _ => recordKindLabel(l, r.kind),
    };
    return ListTile(
      leading: CircleAvatar(
        child: Icon(recordKindIcon(r.kind)),
      ),
      title: Text(title),
      subtitle: Text(
        [
          [formatDate(context, r.date), ?odo].join(' · '),
          if (r.notes.isNotEmpty) r.notes,
        ].join('\n'),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: r.cost == null
          ? null
          : Text(formatMoney(context, r.cost!, vehicle.currencyCode)),
      onTap: () => openRecordEditor(context, vehicle, record: r),
    );
  }
}
