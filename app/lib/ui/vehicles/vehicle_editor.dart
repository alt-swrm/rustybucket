import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/vehicle.dart' as api;
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';
import '../maintenance_names.dart';

/// Opens the editor; returns the saved vehicle, or null if cancelled.
Future<Vehicle?> openVehicleEditor(BuildContext context, {Vehicle? vehicle}) =>
    Navigator.of(context).push<Vehicle>(
      MaterialPageRoute(builder: (_) => VehicleEditor(vehicle: vehicle)),
    );

/// Create or edit a vehicle. New vehicles also pick which preset
/// maintenance types to start with.
class VehicleEditor extends ConsumerStatefulWidget {
  const VehicleEditor({super.key, this.vehicle});

  final Vehicle? vehicle;

  @override
  ConsumerState<VehicleEditor> createState() => _VehicleEditorState();
}

class _VehicleEditorState extends ConsumerState<VehicleEditor> {
  final _form = GlobalKey<FormState>();
  late final Vehicle? _v = widget.vehicle;
  late final _name = TextEditingController(text: _v?.name);
  late final _make = TextEditingController(text: _v?.make);
  late final _model = TextEditingController(text: _v?.model);
  late final _year = TextEditingController(text: _v?.year?.toString());
  late final _plate = TextEditingController(text: _v?.plate);
  late final _vin = TextEditingController(text: _v?.vin);
  late final _currency = TextEditingController(text: _v?.currencyCode);
  late DistanceUnit _unit = _v?.distanceUnit ?? DistanceUnit.km;
  late FuelUnit _fuelUnit = _v?.fuelUnit ?? FuelUnit.litre;
  late final Set<String> _presets = {
    for (final p in api.maintenancePresets()) p.key,
  };
  bool _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_currency.text.isEmpty) {
      final lang = Localizations.localeOf(context).languageCode;
      _currency.text = lang == 'uk' ? 'UAH' : 'EUR';
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _make, _model, _year, _plate, _vin, _currency]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final input = VehicleInput(
      name: _name.text,
      make: _make.text,
      model: _model.text,
      year: parseInt(_year.text),
      plate: _plate.text,
      vin: _vin.text,
      distanceUnit: _unit,
      fuelUnit: _fuelUnit,
      currencyCode: _currency.text,
    );
    try {
      final saved = _v == null
          ? await api.createVehicle(
              input: input,
              presetNames: {for (final k in _presets) k: presetName(l, k) ?? k},
            )
          : await api.updateVehicle(id: _v.id, input: input);
      invalidateData(ref);
      if (_v == null) {
        ref.read(selectedVehicleIdProvider.notifier).select(saved.id);
      }
      if (mounted) Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final presets = api.maintenancePresets();
    return Scaffold(
      appBar: AppBar(
        title: Text(_v == null ? l.addVehicle : l.editVehicle),
        actions: [
          TextButton(
            key: const Key('vehicle_save'),
            onPressed: _busy ? null : _save,
            child: Text(l.save),
          ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('vehicle_name'),
              controller: _name,
              autofocus: _v == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l.vehicleName,
                hintText: l.vehicleNameHint,
              ),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? l.invalidEmptyName : null,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _make,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: l.vehicleMake),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _model,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(labelText: l.vehicleModel),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _year,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(labelText: l.vehicleYear),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _plate,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(labelText: l.vehiclePlate),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _vin,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l.vehicleVin),
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('vehicle_currency'),
              controller: _currency,
              textCapitalization: TextCapitalization.characters,
              maxLength: 3,
              decoration: InputDecoration(
                labelText: l.currency,
                helperText: l.currencyHint,
              ),
              validator: (v) =>
                  RegExp(r'^[A-Za-z]{3}$').hasMatch((v ?? '').trim())
                  ? null
                  : l.invalidCurrencyCode,
            ),
            const SizedBox(height: 16),
            Text(l.distanceUnit, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegmentedButton<DistanceUnit>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: DistanceUnit.km, label: Text(l.unitKm)),
                  ButtonSegment(value: DistanceUnit.mi, label: Text(l.unitMi)),
                ],
                selected: {_unit},
                onSelectionChanged: _v != null
                    ? null
                    : (s) => setState(() {
                        // Miles usually go with US gallons.
                        if (_fuelUnit != FuelUnit.kwh) {
                          _fuelUnit = s.single == DistanceUnit.mi
                              ? FuelUnit.gallon
                              : FuelUnit.litre;
                        }
                        _unit = s.single;
                      }),
              ),
            ),
            if (_v == null) ...[
              const SizedBox(height: 4),
              Text(
                l.distanceUnitFixed,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 16),
            Text(l.fuelUnit, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SegmentedButton<FuelUnit>(
                key: const Key('vehicle_fuel_unit'),
                showSelectedIcon: false,
                segments: [
                  for (final u in FuelUnit.values)
                    ButtonSegment(value: u, label: Text(fuelUnitLabel(l, u))),
                ],
                selected: {_fuelUnit},
                onSelectionChanged: (s) => setState(() => _fuelUnit = s.single),
              ),
            ),
            if (_v == null) ...[
              const SizedBox(height: 24),
              Text(
                l.presetTypesTitle,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                l.presetTypesHint,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              for (final p in presets)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _presets.contains(p.key),
                  onChanged: (on) => setState(
                    () => on == true
                        ? _presets.add(p.key)
                        : _presets.remove(p.key),
                  ),
                  title: Text(presetName(l, p.key) ?? p.key),
                ),
            ],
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
