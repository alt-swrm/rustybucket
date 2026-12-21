import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/maintenance.dart' as api;
import '../../src/rust/domain/maintenance.dart';
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';

/// "every 20 000 km or 24 months"
String intervalSummary(
  BuildContext context,
  AppLocalizations l,
  DistanceUnit unit,
  int? distance,
  int? months,
) => [
  if (distance != null)
    l.everyDistance(formatInt(context, distance), unitLabel(l, unit)),
  if (months != null) l.everyMonths(months),
].join(l.orSeparator);

/// A vehicle's maintenance types: list, add, edit, archive, delete.
class MaintenanceTypesScreen extends ConsumerWidget {
  const MaintenanceTypesScreen({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final types = ref.watch(maintenanceTypesProvider(vehicle.id));
    return Scaffold(
      appBar: AppBar(title: Text('${l.maintenanceTypes} · ${vehicle.name}')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_maintenance_type'),
        onPressed: () => openMaintenanceTypeEditor(context, vehicle),
        icon: const Icon(Icons.add),
        label: Text(l.addMaintenanceType),
      ),
      body: switch (types) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            for (final t in value)
              ListTile(
                title: Text(t.name),
                subtitle: Text(
                  [
                    intervalSummary(
                      context,
                      l,
                      vehicle.distanceUnit,
                      t.intervalDistance,
                      t.intervalMonths,
                    ),
                    if (t.archived) l.archived,
                  ].join(' · '),
                ),
                enabled: !t.archived,
                onTap: () =>
                    openMaintenanceTypeEditor(context, vehicle, type: t),
              ),
          ],
        ),
        AsyncError(:final error) => Center(
          child: Text(describeError(l, error)),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

Future<void> openMaintenanceTypeEditor(
  BuildContext context,
  Vehicle vehicle, {
  MaintenanceType? type,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => MaintenanceTypeEditor(vehicle: vehicle, type: type),
  ),
);

class MaintenanceTypeEditor extends ConsumerStatefulWidget {
  const MaintenanceTypeEditor({super.key, required this.vehicle, this.type});

  final Vehicle vehicle;
  final MaintenanceType? type;

  @override
  ConsumerState<MaintenanceTypeEditor> createState() =>
      _MaintenanceTypeEditorState();
}

enum _Action { archive, delete }

class _MaintenanceTypeEditorState extends ConsumerState<MaintenanceTypeEditor> {
  final _form = GlobalKey<FormState>();
  late final MaintenanceType? _t = widget.type;
  late final _name = TextEditingController(text: _t?.name);
  late final _distance = TextEditingController(
    text: _t?.intervalDistance?.toString(),
  );
  late final _months = TextEditingController(
    text: _t?.intervalMonths?.toString(),
  );
  late final _baselineOdo = TextEditingController(
    text: _t?.baselineOdometer?.toString(),
  );
  late String? _baselineDate = _t?.baselineDate;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _distance, _months, _baselineOdo]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _baselineDate == null ? now : parseIsoDate(_baselineDate!),
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null) setState(() => _baselineDate = isoDate(picked));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l = AppLocalizations.of(context);
    final input = MaintenanceTypeInput(
      name: _name.text,
      intervalDistance: parseInt(_distance.text),
      intervalMonths: parseInt(_months.text),
      baselineDate: _baselineDate,
      baselineOdometer: parseInt(_baselineOdo.text),
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_t == null) {
        await api.createMaintenanceType(
          vehicleId: widget.vehicle.id,
          input: input,
        );
      } else {
        await api.updateMaintenanceType(id: _t.id, input: input);
      }
      invalidateData(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _act(_Action a) async {
    final l = AppLocalizations.of(context);
    final t = _t!;
    try {
      switch (a) {
        case _Action.archive:
          await api.setMaintenanceTypeArchived(id: t.id, archived: !t.archived);
        case _Action.delete:
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: Text(l.deleteNamed(t.name)),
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
          await api.deleteMaintenanceType(id: t.id);
      }
      invalidateData(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final unit = unitLabel(l, widget.vehicle.distanceUnit);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    return Scaffold(
      appBar: AppBar(
        title: Text(_t == null ? l.addMaintenanceType : l.editMaintenanceType),
        actions: [
          TextButton(
            key: const Key('type_save'),
            onPressed: _busy ? null : _save,
            child: Text(l.save),
          ),
          if (_t != null)
            PopupMenuButton<_Action>(
              onSelected: _act,
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _Action.archive,
                  child: Text(_t.archived ? l.unarchive : l.archive),
                ),
                PopupMenuItem(value: _Action.delete, child: Text(l.delete)),
              ],
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('type_name'),
              controller: _name,
              autofocus: _t == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.vehicleName),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? l.invalidEmptyName : null,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const Key('type_distance'),
                    controller: _distance,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: InputDecoration(
                      labelText: l.intervalDistance(unit),
                    ),
                    validator: (_) =>
                        _distance.text.isEmpty && _months.text.isEmpty
                        ? l.invalidIntervalRequired
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const Key('type_months'),
                    controller: _months,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: InputDecoration(labelText: l.intervalMonths),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(l.intervalHint, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 24),
            Text(
              l.lastDoneBeforeApp,
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              l.lastDoneBeforeAppHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l.date,
                      suffixIcon: _baselineDate == null
                          ? null
                          : IconButton(
                              tooltip: l.clear,
                              icon: const Icon(Icons.clear),
                              onPressed: () =>
                                  setState(() => _baselineDate = null),
                            ),
                    ),
                    child: InkWell(
                      onTap: _pickDate,
                      child: Text(
                        _baselineDate == null
                            ? '—'
                            : formatDate(context, _baselineDate!),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _baselineOdo,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    decoration: InputDecoration(
                      labelText: l.odometerUnit(unit),
                    ),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
