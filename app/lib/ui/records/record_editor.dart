import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/record.dart' as api;
import '../../src/rust/domain/record.dart';
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';
import '../vehicles/maintenance_types_screen.dart';

Future<void> openRecordEditor(
  BuildContext context,
  Vehicle vehicle, {
  Record? record,
  RecordKind kind = RecordKind.mileage,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) =>
        RecordEditor(vehicle: vehicle, record: record, initialKind: kind),
  ),
);

/// Add or edit a mileage or maintenance record. Before saving, the reading
/// is checked against its neighbours and an odd one must be confirmed.
class RecordEditor extends ConsumerStatefulWidget {
  const RecordEditor({
    super.key,
    required this.vehicle,
    this.record,
    this.initialKind = RecordKind.mileage,
  });

  final Vehicle vehicle;
  final Record? record;
  final RecordKind initialKind;

  @override
  ConsumerState<RecordEditor> createState() => _RecordEditorState();
}

class _RecordEditorState extends ConsumerState<RecordEditor> {
  final _form = GlobalKey<FormState>();
  late final Record? _r = widget.record;
  late RecordKind _kind = _r?.kind ?? widget.initialKind;
  late String _date = _r?.date ?? isoDate(DateTime.now());
  late final _odometer = TextEditingController(text: _r?.odometer.toString());
  late final _cost = TextEditingController(
    text: _r?.cost == null ? '' : moneyInput(_r!.cost!),
  );
  late final _notes = TextEditingController(text: _r?.notes);
  late final Set<String> _types = {...?_r?.typeIds};
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _odometer.dispose();
    _cost.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseIsoDate(_date),
      firstDate: DateTime(1950),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = isoDate(picked));
  }

  Future<bool> _confirmConflict(OdometerConflict c) async {
    final l = AppLocalizations.of(context);
    final date = formatDate(context, c.date);
    final odo =
        '${formatInt(context, c.odometer)} ${unitLabel(l, widget.vehicle.distanceUnit)}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.odometerConflictTitle),
        content: Text(
          c.earlier
              ? l.odometerConflictEarlier(date, odo)
              : l.odometerConflictLater(date, odo),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('save_anyway'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.saveAnyway),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _save() async {
    final l = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    if (_kind == RecordKind.maintenance && _types.isEmpty) {
      setState(() => _error = l.invalidMaintenanceTypeRequired);
      return;
    }
    final odometer = parseInt(_odometer.text)!;
    final maintenance = _kind == RecordKind.maintenance;
    final input = RecordInput(
      vehicleId: widget.vehicle.id,
      kind: _kind,
      date: _date,
      odometer: odometer,
      cost: maintenance ? parseMoney(_cost.text) : null,
      notes: _notes.text,
      typeIds: maintenance ? _types.toList() : const [],
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final conflict = await api.checkOdometer(
        vehicleId: widget.vehicle.id,
        except: _r?.id,
        date: _date,
        odometer: odometer,
      );
      if (conflict != null && !await _confirmConflict(conflict)) return;
      if (_r == null) {
        await api.createRecord(input: input);
      } else {
        await api.updateRecord(id: _r.id, input: input);
      }
      invalidateData(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.deleteRecordTitle),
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
    try {
      await api.deleteRecord(id: _r!.id);
      invalidateData(ref);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = widget.vehicle;
    final unit = unitLabel(l, v.distanceUnit);
    final types = ref.watch(maintenanceTypesProvider(v.id)).value ?? const [];
    final latest = ref.watch(forecastProvider(v.id)).value;
    // Archived types stay visible only where this record already uses them.
    final shown = types
        .where((t) => !t.archived || _types.contains(t.id))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _r != null
              ? l.editRecord
              : (_kind == RecordKind.mileage ? l.addMileage : l.addMaintenance),
        ),
        actions: [
          TextButton(
            key: const Key('record_save'),
            onPressed: _busy ? null : _save,
            child: Text(l.save),
          ),
          if (_r != null)
            IconButton(
              key: const Key('record_delete'),
              tooltip: l.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _delete,
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: SegmentedButton<RecordKind>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: RecordKind.mileage,
                    icon: const Icon(Icons.speed),
                    label: Text(l.recordKindMileage),
                  ),
                  ButtonSegment(
                    value: RecordKind.maintenance,
                    icon: const Icon(Icons.build_outlined),
                    label: Text(l.recordKindMaintenance),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.single),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: l.date),
                    child: InkWell(
                      key: const Key('record_date'),
                      onTap: _pickDate,
                      child: Text(formatDate(context, _date)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const Key('record_odometer'),
                    controller: _odometer,
                    autofocus: _r == null,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: l.odometerUnit(unit),
                      hintText: latest?.estimatedOdometer == null
                          ? null
                          : '≈ ${latest!.estimatedOdometer}',
                    ),
                    validator: (t) =>
                        parseInt(t ?? '') == null ? l.odometerRequired : null,
                  ),
                ),
              ],
            ),
            if (_kind == RecordKind.maintenance) ...[
              const SizedBox(height: 24),
              Text(
                l.whatWasDone,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                Text(l.noMaintenanceTypes)
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final t in shown)
                      FilterChip(
                        label: Text(t.name),
                        selected: _types.contains(t.id),
                        onSelected: (on) => setState(
                          () => on ? _types.add(t.id) : _types.remove(t.id),
                        ),
                      ),
                  ],
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => openMaintenanceTypeEditor(context, v),
                  icon: const Icon(Icons.add),
                  label: Text(l.addMaintenanceType),
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('record_cost'),
                controller: _cost,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: l.costIn(v.currencyCode),
                ),
                validator: (t) =>
                    (t ?? '').trim().isEmpty || parseMoney(t!) != null
                    ? null
                    : l.invalidNumber,
              ),
            ],
            const SizedBox(height: 8),
            TextFormField(
              controller: _notes,
              minLines: 1,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.notes),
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
