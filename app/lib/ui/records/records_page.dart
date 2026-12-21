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
    return switch (records) {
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
        itemBuilder: (context, i) =>
            _RecordTile(vehicle: vehicle, record: value[i], typeNames: types),
      ),
      AsyncError(:final error) => Center(child: Text(describeError(l, error))),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({
    required this.vehicle,
    required this.record,
    required this.typeNames,
  });

  final Vehicle vehicle;
  final Record record;
  final Map<String, String> typeNames;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final r = record;
    final maintenance = r.kind == RecordKind.maintenance;
    final odo =
        '${formatInt(context, r.odometer)} ${unitLabel(l, vehicle.distanceUnit)}';
    final title = maintenance
        ? r.typeIds.map((id) => typeNames[id] ?? '?').join(', ')
        : l.recordKindMileage;
    return ListTile(
      leading: CircleAvatar(
        child: Icon(maintenance ? Icons.build_outlined : Icons.speed),
      ),
      title: Text(title),
      subtitle: Text(
        [
          '${formatDate(context, r.date)} · $odo',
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
