import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../l10n/gen/app_localizations.dart';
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
