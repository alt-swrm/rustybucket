import '../l10n/gen/app_localizations.dart';

/// Localized name of a preset maintenance type (`Preset.key`).
String? presetName(AppLocalizations l, String key) => switch (key) {
  'engine_oil' => l.presetEngineOil,
  'air_filter' => l.presetAirFilter,
  'cabin_filter' => l.presetCabinFilter,
  'fuel_filter' => l.presetFuelFilter,
  'spark_plugs' => l.presetSparkPlugs,
  'brake_fluid' => l.presetBrakeFluid,
  'brake_pads' => l.presetBrakePads,
  'coolant' => l.presetCoolant,
  'transmission_fluid' => l.presetTransmissionFluid,
  'timing_belt' => l.presetTimingBelt,
  _ => null,
};
