import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
import '../src/rust/domain/record.dart';
import '../src/rust/domain/vehicle.dart';

String _locale(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();

/// Whole number with grouping, e.g. `123 456`.
String formatInt(BuildContext context, int n) =>
    NumberFormat.decimalPattern(_locale(context)).format(n);

/// `YYYY-MM-DD` as a short local date, e.g. `21 Dec 2026`.
String formatDate(BuildContext context, String iso) =>
    DateFormat.yMMMd(_locale(context)).format(DateTime.parse(iso));

String unitLabel(AppLocalizations l, DistanceUnit u) => switch (u) {
  DistanceUnit.km => l.unitKm,
  DistanceUnit.mi => l.unitMi,
};

/// Costs are kept in hundredths of the currency (cents, kopiykas).
String formatMoney(BuildContext context, int minor, String currency) =>
    NumberFormat.currency(
      locale: _locale(context),
      name: currency,
      symbol: '$currency ',
      decimalDigits: 2,
    ).format(minor / 100);

/// `1500`, `1 500,5` or `1500.50` → minor units; null if not a number.
int? parseMoney(String text) {
  final t = text
      .replaceAll(RegExp(r'[\s\u00a0\u202f]'), '')
      .replaceAll(',', '.');
  if (t.isEmpty) return null;
  if (!RegExp(r'^\d+(\.\d{0,2})?$').hasMatch(t)) return null;
  final parts = t.split('.');
  final whole = int.parse(parts[0]);
  final frac = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
  return whole * 100 + int.parse(frac.isEmpty ? '0' : frac);
}

/// Minor units back to an editable string, `1500.5` → `1500.50`.
String moneyInput(int minor) =>
    '${minor ~/ 100}.${(minor % 100).toString().padLeft(2, '0')}';

/// Digits only (spaces allowed); null if empty or not a whole number.
int? parseInt(String text) {
  final t = text.replaceAll(RegExp(r'[\s\u00a0\u202f]'), '');
  return t.isEmpty ? null : int.tryParse(t);
}

String fuelUnitLabel(AppLocalizations l, FuelUnit u) => switch (u) {
  FuelUnit.litre => l.unitLitre,
  FuelUnit.gallon => l.unitGallon,
  FuelUnit.kwh => l.unitKwh,
};

/// `40`, `40,5` or `40.125` → thousandths; null if not a number above 0.
int? parseQuantity(String text) {
  final t = text
      .replaceAll(RegExp(r'[\s\u00a0\u202f]'), '')
      .replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{0,3})?$').hasMatch(t)) return null;
  final parts = t.split('.');
  final frac = parts.length > 1 ? parts[1].padRight(3, '0') : '000';
  final milli = int.parse(parts[0]) * 1000 + int.parse(frac);
  return milli > 0 ? milli : null;
}

/// Thousandths back to an editable string, `40500` → `40.5`.
String quantityInput(int milli) {
  final frac = (milli % 1000).toString().padLeft(3, '0');
  final trimmed = frac.replaceFirst(RegExp(r'0+$'), '');
  return trimmed.isEmpty ? '${milli ~/ 1000}' : '${milli ~/ 1000}.$trimmed';
}

/// A quantity in thousandths, localized with up to 2 decimals: `40,5`.
String formatQuantity(BuildContext context, int milli) =>
    NumberFormat('#,##0.##', _locale(context)).format(milli / 1000);

/// Consumption the way it's usually quoted: per 100 km for kilometres
/// (`6,4 l/100 km`), distance per unit for miles (`34,2 mpg`).
String formatConsumption(
  BuildContext context,
  AppLocalizations l,
  Vehicle v,
  int quantityMilli,
  int distance,
) {
  final q = quantityMilli / 1000;
  final f = NumberFormat('0.0', _locale(context));
  return switch (v.distanceUnit) {
    DistanceUnit.km => l.consumptionPer100(
      f.format(q / distance * 100),
      fuelUnitLabel(l, v.fuelUnit),
      l.unitKm,
    ),
    DistanceUnit.mi => v.fuelUnit == FuelUnit.gallon
        ? l.consumptionMpg(f.format(distance / q))
        : l.consumptionPerUnit(
            f.format(distance / q),
            l.unitMi,
            fuelUnitLabel(l, v.fuelUnit),
          ),
  };
}

/// Mileage and fuel records are readings themselves; other kinds may leave
/// the odometer empty (maintenance, tracking and repairs then use an estimate).
bool needsOdometer(RecordKind k) =>
    k == RecordKind.mileage || k == RecordKind.fuel;

String recordKindLabel(AppLocalizations l, RecordKind k) => switch (k) {
  RecordKind.mileage => l.recordKindMileage,
  RecordKind.maintenance => l.recordKindMaintenance,
  RecordKind.tracking => l.recordKindTracking,
  RecordKind.fuel => l.recordKindFuel,
  RecordKind.expense => l.recordKindExpense,
  RecordKind.repair => l.recordKindRepair,
};

IconData recordKindIcon(RecordKind k) => switch (k) {
  RecordKind.mileage => Icons.speed,
  RecordKind.maintenance => Icons.build_outlined,
  RecordKind.tracking => Icons.swap_horiz,
  RecordKind.fuel => Icons.local_gas_station_outlined,
  RecordKind.expense => Icons.receipt_long_outlined,
  RecordKind.repair => Icons.handyman_outlined,
};

String expenseCategoryLabel(AppLocalizations l, ExpenseCategory c) =>
    switch (c) {
      ExpenseCategory.insurance => l.categoryInsurance,
      ExpenseCategory.tax => l.categoryTax,
      ExpenseCategory.parking => l.categoryParking,
      ExpenseCategory.wash => l.categoryWash,
      ExpenseCategory.parts => l.categoryParts,
      ExpenseCategory.tolls => l.categoryTolls,
      ExpenseCategory.fines => l.categoryFines,
      ExpenseCategory.other => l.categoryOther,
    };
