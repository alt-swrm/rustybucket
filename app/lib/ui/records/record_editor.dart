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
import '../vehicles/tracked_items_screen.dart';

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

/// Add or edit a record of any kind. Before saving, the reading is checked
/// against its neighbours and an odd one must be confirmed.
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
  late final _odometer = TextEditingController(
    text: _r?.odometer?.toString(),
  );
  late final _quantity = TextEditingController(
    text: _r?.fuel == null ? '' : quantityInput(_r!.fuel!.quantityMilli),
  );
  late bool _full = _r?.fuel?.full ?? true;
  late bool _missed = _r?.fuel?.missed ?? false;
  late final _title = TextEditingController(text: _r?.repair?.title);
  late RepairWork _work = _r?.repair?.work ?? RepairWork.repair;
  late ExpenseCategory _category =
      _r?.expenseCategory ?? ExpenseCategory.insurance;
  late final _cost = TextEditingController(
    text: _r?.cost == null ? '' : moneyInput(_r!.cost!),
  );
  late final _notes = TextEditingController(text: _r?.notes);
  late final Set<String> _types = {...?_r?.typeIds};
  late String? _itemId = _r?.tracking?.itemId;
  late TrackingAction? _action = _r?.tracking?.action;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _odometer.dispose();
    _quantity.dispose();
    _title.dispose();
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
    if (_kind == RecordKind.tracking && _itemId == null) {
      setState(() => _error = l.invalidTrackedItemRequired);
      return;
    }
    final odometer = parseInt(_odometer.text);
    final maintenance = _kind == RecordKind.maintenance;
    final tracking = _kind == RecordKind.tracking;
    final input = RecordInput(
      vehicleId: widget.vehicle.id,
      kind: _kind,
      date: _date,
      odometer: odometer,
      cost: _kind == RecordKind.mileage ? null : parseMoney(_cost.text),
      notes: _notes.text,
      typeIds: maintenance ? _types.toList() : const [],
      tracking: tracking
          ? TrackingEvent(
              itemId: _itemId!,
              action: _action ?? _defaultAction(_itemId!),
            )
          : null,
      fuel: _kind == RecordKind.fuel
          ? FuelFill(
              quantityMilli: parseQuantity(_quantity.text)!,
              full: _full,
              missed: _missed,
            )
          : null,
      expenseCategory: _kind == RecordKind.expense ? _category : null,
      repair: _kind == RecordKind.repair
          ? RepairDetails(title: _title.text, work: _work)
          : null,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final conflict = odometer == null
          ? null
          : await api.checkOdometer(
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

  /// "54.90 per l" under the cost of a fill-up, once both are entered.
  String? _pricePerUnit(BuildContext context, AppLocalizations l) {
    if (_kind != RecordKind.fuel) return null;
    final q = parseQuantity(_quantity.text);
    final c = parseMoney(_cost.text);
    if (q == null || c == null) return null;
    final v = widget.vehicle;
    return l.pricePerUnit(
      formatMoney(context, (c * 1000 / q).round(), v.currencyCode),
      fuelUnitLabel(l, v.fuelUnit),
    );
  }

  /// Remove what's on, install what's off.
  TrackingAction _defaultAction(String itemId) {
    final totals =
        ref.read(trackingTotalsProvider(widget.vehicle.id)).value ?? const [];
    final on = totals.where((t) => t.item.id == itemId).firstOrNull?.installed;
    return on == true ? TrackingAction.remove : TrackingAction.install;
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
    // What the odometer showed on the chosen date, from the other readings.
    final estimate = ref
        .watch(odometerEstimateProvider((vehicleId: v.id, date: _date)))
        .value;
    final optional = !needsOdometer(_kind);
    final estimateText = estimate == null
        ? null
        : '≈ ${formatInt(context, estimate)}';
    ref.watch(trackingTotalsProvider(v.id));
    final items = (ref.watch(trackedItemsProvider(v.id)).value ?? const [])
        .where((t) => !t.archived || t.id == _itemId)
        .toList();
    // Archived types stay visible only where this record already uses them.
    final shown = types
        .where((t) => !t.archived || _types.contains(t.id))
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _r != null
              ? l.editRecord
              : switch (_kind) {
                  RecordKind.mileage => l.addMileage,
                  RecordKind.maintenance => l.addMaintenance,
                  RecordKind.tracking => l.addTracking,
                  RecordKind.fuel => l.addFuel,
                  RecordKind.expense => l.addExpense,
                  RecordKind.repair => l.addRepair,
                },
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
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final k in RecordKind.values)
                  ChoiceChip(
                    key: Key('kind_${k.name}'),
                    avatar: Icon(recordKindIcon(k)),
                    showCheckmark: false,
                    label: Text(recordKindLabel(l, k)),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = k),
                  ),
              ],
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
                      labelText: optional
                          ? l.odometerOptional(unit)
                          : l.odometerUnit(unit),
                      hintText: estimateText,
                      helperText:
                          optional &&
                              _kind != RecordKind.expense &&
                              estimateText != null
                          ? l.odometerEstimated
                          : null,
                      helperMaxLines: 2,
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (t) =>
                        parseInt(t ?? '') == null &&
                            (!optional || (t ?? '').trim().isNotEmpty)
                        ? l.odometerRequired
                        : null,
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
            ],
            if (_kind == RecordKind.tracking) ...[
              const SizedBox(height: 16),
              if (items.isEmpty)
                Text(l.noTrackedItems)
              else
                DropdownButtonFormField<String>(
                  key: const Key('record_item'),
                  initialValue: items.any((t) => t.id == _itemId)
                      ? _itemId
                      : null,
                  decoration: InputDecoration(labelText: l.trackingItem),
                  items: [
                    for (final t in items)
                      DropdownMenuItem(value: t.id, child: Text(t.name)),
                  ],
                  onChanged: (id) => setState(() {
                    _itemId = id;
                    if (_r == null && id != null) _action = _defaultAction(id);
                  }),
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => openTrackedItemEditor(context, v),
                  icon: const Icon(Icons.add),
                  label: Text(l.addTrackedItem),
                ),
              ),
              if (_itemId != null)
                Center(
                  child: SegmentedButton<TrackingAction>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment(
                        value: TrackingAction.install,
                        label: Text(l.actionInstall),
                      ),
                      ButtonSegment(
                        value: TrackingAction.remove,
                        label: Text(l.actionRemove),
                      ),
                    ],
                    selected: {_action ?? _defaultAction(_itemId!)},
                    onSelectionChanged: (sel) =>
                        setState(() => _action = sel.single),
                  ),
                ),
            ],
            if (_kind == RecordKind.fuel) ...[
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('record_quantity'),
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: l.fuelQuantity(fuelUnitLabel(l, v.fuelUnit)),
                ),
                onChanged: (_) => setState(() {}),
                validator: (t) => parseQuantity(t ?? '') == null
                    ? l.invalidFuelQuantityRequired
                    : null,
              ),
              SwitchListTile(
                key: const Key('record_full'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.fuelFull),
                subtitle: Text(l.fuelFullHint),
                value: _full,
                onChanged: (on) => setState(() => _full = on),
              ),
              SwitchListTile(
                key: const Key('record_missed'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.fuelMissed),
                subtitle: Text(l.fuelMissedHint),
                value: _missed,
                onChanged: (on) => setState(() => _missed = on),
              ),
            ],
            if (_kind == RecordKind.repair) ...[
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('record_title'),
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l.repairTitle,
                  hintText: _work == RepairWork.upgrade
                      ? l.repairTitleHintUpgrade
                      : l.repairTitleHintRepair,
                ),
                validator: (t) => (t ?? '').trim().isEmpty
                    ? l.invalidRepairTitleRequired
                    : null,
              ),
              const SizedBox(height: 12),
              Center(
                child: SegmentedButton<RepairWork>(
                  key: const Key('record_work'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: RepairWork.repair,
                      icon: const Icon(Icons.build_circle_outlined),
                      label: Text(l.repairWorkRepair),
                    ),
                    ButtonSegment(
                      value: RepairWork.upgrade,
                      icon: const Icon(Icons.add_circle_outline),
                      label: Text(l.repairWorkUpgrade),
                    ),
                  ],
                  selected: {_work},
                  onSelectionChanged: (s) => setState(() => _work = s.single),
                ),
              ),
            ],
            if (_kind == RecordKind.expense) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<ExpenseCategory>(
                key: const Key('record_category'),
                initialValue: _category,
                decoration: InputDecoration(labelText: l.expenseCategory),
                items: [
                  for (final c in ExpenseCategory.values)
                    DropdownMenuItem(
                      value: c,
                      child: Text(expenseCategoryLabel(l, c)),
                    ),
                ],
                onChanged: (c) => setState(() => _category = c ?? _category),
              ),
            ],
            if (_kind != RecordKind.mileage) ...[
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('record_cost'),
                controller: _cost,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: l.costIn(v.currencyCode),
                  helperText: _pricePerUnit(context, l),
                ),
                onChanged: (_) => setState(() {}),
                validator: (t) => (t ?? '').trim().isEmpty
                    ? (_kind == RecordKind.expense
                          ? l.invalidCostRequired
                          : null)
                    : parseMoney(t!) == null
                    ? l.invalidNumber
                    : null,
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
