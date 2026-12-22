import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/domain/costs.dart';
import '../../src/rust/domain/forecast.dart';
import '../../src/rust/domain/fuel.dart';
import '../../src/rust/domain/tracking.dart';
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';
import '../vehicles/maintenance_types_screen.dart';

/// Next maintenance for the selected vehicle, most urgent first; then
/// tracked items, fuel and costs.
class ReportsPage extends ConsumerWidget {
  const ReportsPage({super.key, required this.vehicle});

  final Vehicle vehicle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final tracking =
        ref.watch(trackingTotalsProvider(vehicle.id)).value ?? const [];
    final active = tracking
        .where((t) => !t.item.archived || t.spans.isNotEmpty)
        .toList();
    final fuel = ref.watch(fuelStatsProvider(vehicle.id)).value;
    final costs = ref.watch(costSummaryProvider(vehicle.id)).value;
    return switch (ref.watch(forecastProvider(vehicle.id))) {
      AsyncData(:final value) => ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _Summary(vehicle: vehicle, forecast: value),
          _Header(l.sectionMaintenance),
          if (value.items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l.noMaintenanceTypes, textAlign: TextAlign.center),
            ),
          for (final item in value.items)
            _DueTile(vehicle: vehicle, item: item),
          if (active.isNotEmpty) ...[
            _Header(l.sectionTracking),
            for (final t in active) _TrackingTile(vehicle: vehicle, totals: t),
          ],
          if (fuel != null && fuel.fillCount > 0) ...[
            _Header(l.sectionFuel),
            _FuelTiles(vehicle: vehicle, stats: fuel),
          ],
          if (costs != null && costs.allTime.total > 0) ...[
            _Header(l.sectionCosts),
            _CostTiles(vehicle: vehicle, summary: costs),
          ],
        ],
      ),
      AsyncError(:final error) => Center(child: Text(describeError(l, error))),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.vehicle, required this.forecast});

  final Vehicle vehicle;
  final Forecast forecast;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final f = forecast;
    final unit = unitLabel(l, vehicle.distanceUnit);
    String dist(int n) => '${formatInt(context, n)} $unit';
    final theme = Theme.of(context);
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(value, style: theme.textTheme.titleMedium),
        ],
      ),
    );
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                stat(
                  l.latestReading,
                  f.latestOdometer == null ? '—' : dist(f.latestOdometer!),
                ),
                stat(
                  l.estimatedNow,
                  f.estimatedOdometer == null
                      ? '—'
                      : dist(f.estimatedOdometer!),
                ),
                stat(
                  l.drivingRate,
                  f.dailyRate == null
                      ? '—'
                      : l.perMonth(
                          formatInt(context, (f.dailyRate! * 30.44).round()),
                          unit,
                        ),
                ),
              ],
            ),
            if (f.dailyRate == null) ...[
              const SizedBox(height: 12),
              Text(l.notEnoughData, style: theme.textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }
}

class _DueTile extends ConsumerWidget {
  const _DueTile({required this.vehicle, required this.item});

  final Vehicle vehicle;
  final DueItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final i = item;
    final unit = unitLabel(l, vehicle.distanceUnit);
    final (color, icon, statusText) = switch (i.status) {
      DueStatus.overdue => (scheme.error, Icons.error_outline, l.statusOverdue),
      DueStatus.dueSoon => (scheme.tertiary, Icons.schedule, l.statusDueSoon),
      DueStatus.ok => (scheme.primary, Icons.check_circle_outline, null),
      DueStatus.unknown => (
        scheme.outline,
        Icons.help_outline,
        l.statusUnknown,
      ),
    };

    final lines = <String>[];
    if (i.dueDate != null) {
      final days = i.remainingDays!;
      final when = days >= 0 ? l.inDays(days) : l.daysAgo(-days);
      final due = [
        l.dueOn(formatDate(context, i.dueDate!)),
        if (i.dueOdometer != null)
          l.dueAt(formatInt(context, i.dueOdometer!), unit),
      ].join(' ');
      lines.add('$due · $when');
    } else if (i.dueOdometer != null) {
      lines.add(l.dueAt(formatInt(context, i.dueOdometer!), unit));
    }
    if (i.remainingDistance != null) {
      final d = i.remainingDistance!;
      lines.add(
        d > 0
            ? l.distanceLeft(formatInt(context, d), unit)
            : l.distanceOver(formatInt(context, -d), unit),
      );
    }
    if (i.lastDate != null && i.lastOdometer != null) {
      lines.add(
        l.lastDone(
          formatDate(context, i.lastDate!),
          '${i.lastOdometerEstimated ? '≈ ' : ''}'
          '${formatInt(context, i.lastOdometer!)}',
          unit,
        ),
      );
    } else if (i.lastDate != null) {
      lines.add(l.lastDoneDate(formatDate(context, i.lastDate!)));
    } else if (i.lastOdometer != null) {
      lines.add(l.lastDoneOdometer(formatInt(context, i.lastOdometer!), unit));
    }
    if (statusText != null) lines.insert(0, statusText);

    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(i.name),
      subtitle: Text(lines.join('\n')),
      isThreeLine: lines.length > 1,
      onTap: () async {
        final types = await ref.read(
          maintenanceTypesProvider(vehicle.id).future,
        );
        final t = types.where((t) => t.id == i.typeId).firstOrNull;
        if (t != null && context.mounted) {
          await openMaintenanceTypeEditor(context, vehicle, type: t);
        }
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

/// An item's totals; expands to its spans, newest first.
class _TrackingTile extends StatelessWidget {
  const _TrackingTile({required this.vehicle, required this.totals});

  final Vehicle vehicle;
  final ItemTotals totals;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = totals;
    final unit = unitLabel(l, vehicle.distanceUnit);
    String dist(int n) => '${formatInt(context, n)} $unit';
    return ExpansionTile(
      leading: Icon(
        t.installed ? Icons.check_circle : Icons.circle_outlined,
        color: t.installed ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(t.item.name),
      subtitle: Text(
        [
          '${dist(t.totalDistance)} · ${l.daysCount(t.totalDays)}',
          if (t.installed) l.installedNow,
        ].join(' · '),
      ),
      children: [
        for (final s in t.spans)
          ListTile(
            dense: true,
            title: Text(
              '${formatDate(context, s.startDate)} – '
              '${s.endDate == null ? l.spanNow : formatDate(context, s.endDate!)}',
            ),
            trailing: Text('${dist(s.distance)} · ${l.daysCount(s.days)}'),
          ),
        if (t.item.initialDistance > 0)
          ListTile(
            dense: true,
            title: Text(
              l.beforeApp(formatInt(context, t.item.initialDistance), unit),
            ),
          ),
      ],
    );
  }
}

class _FuelTiles extends StatelessWidget {
  const _FuelTiles({required this.vehicle, required this.stats});

  final Vehicle vehicle;
  final FuelStats stats;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = stats;
    final v = vehicle;
    final fuelUnit = fuelUnitLabel(l, v.fuelUnit);
    final last = s.spans.lastOrNull;
    return Column(
      children: [
        ListTile(
          key: const Key('fuel_average'),
          leading: const Icon(Icons.local_gas_station_outlined),
          title: Text(
            s.measuredDistance > 0
                ? formatConsumption(
                    context,
                    l,
                    v,
                    s.measuredQuantityMilli,
                    s.measuredDistance,
                  )
                : '—',
          ),
          subtitle: Text(
            s.measuredDistance > 0
                ? l.fuelAverageOver(
                    formatInt(context, s.measuredDistance),
                    unitLabel(l, v.distanceUnit),
                  )
                : l.fuelNeedsTwoFull,
          ),
        ),
        if (last != null)
          ListTile(
            leading: const Icon(Icons.history),
            title: Text(
              formatConsumption(
                context,
                l,
                v,
                last.quantityMilli,
                last.distance,
              ),
            ),
            subtitle: Text(
              l.fuelLastSpan(
                formatDate(context, last.fromDate),
                formatDate(context, last.toDate),
              ),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.payments_outlined),
          title: Text(
            l.fuelBought(
              formatQuantity(context, s.totalQuantityMilli),
              fuelUnit,
              s.fillCount,
            ),
          ),
          subtitle: s.averagePrice == null
              ? null
              : Text(
                  [
                    formatMoney(context, s.totalCost, v.currencyCode),
                    l.pricePerUnitAverage(
                      formatMoney(context, s.averagePrice!, v.currencyCode),
                      fuelUnit,
                    ),
                  ].join(' · '),
                ),
        ),
      ],
    );
  }
}

class _CostTiles extends StatelessWidget {
  const _CostTiles({required this.vehicle, required this.summary});

  final Vehicle vehicle;
  final CostSummary summary;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = summary;
    String money(int minor) => formatMoney(context, minor, vehicle.currencyCode);
    final unit = unitLabel(l, vehicle.distanceUnit);
    return Column(
      children: [
        ListTile(
          key: const Key('costs_12_months'),
          leading: const Icon(Icons.calendar_month_outlined),
          title: Text(l.costsLast12Months),
          trailing: Text(money(s.last12Months.total)),
        ),
        ListTile(
          leading: const Icon(Icons.functions),
          title: Text(l.costsAllTime),
          subtitle: s.costPer100 == null
              ? null
              : Text(
                  [
                    l.costPer100(money(s.costPer100!), unit),
                    if (s.allTime.fuel > 0)
                      l.fuelCostPer100(money(s.fuelCostPer100!), unit),
                  ].join('\n'),
                ),
          trailing: Text(money(s.allTime.total)),
        ),
        for (final y in s.years)
          ExpansionTile(
            key: Key('costs_${y.year}'),
            leading: const Icon(Icons.event_note_outlined),
            title: Text('${y.year}'),
            trailing: Text(money(y.costs.total)),
            children: [
              for (final (label, amount) in _lines(l, y.costs))
                ListTile(
                  dense: true,
                  title: Text(label),
                  trailing: Text(money(amount)),
                ),
            ],
          ),
      ],
    );
  }

  static List<(String, int)> _lines(AppLocalizations l, CostBreakdown c) => [
    if (c.maintenance != 0) (l.recordKindMaintenance, c.maintenance),
    if (c.fuel != 0) (l.recordKindFuel, c.fuel),
    if (c.tracking != 0) (l.recordKindTracking, c.tracking),
    if (c.repairs != 0) (l.costsRepairs, c.repairs),
    if (c.upgrades != 0) (l.costsUpgrades, c.upgrades),
    for (final e in c.expenses) (expenseCategoryLabel(l, e.category), e.amount),
  ];
}
