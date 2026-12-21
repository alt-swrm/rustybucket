import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/files.dart';
import '../../src/rust/api/report.dart' as api;
import '../../src/rust/domain/export.dart';
import '../../src/rust/domain/record.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';

/// Records as a CSV file: pick vehicles, a date range and kinds, then save.
class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key});

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  /// Null: all vehicles.
  String? _vehicleId;
  String? _from;
  String? _to;
  final Set<RecordKind> _kinds = {...RecordKind.values};
  bool _busy = false;
  String? _error;

  Future<void> _pick(bool from) async {
    final current = from ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: current == null ? DateTime.now() : parseIsoDate(current),
      firstDate: DateTime(1950),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked == null) return;
    setState(() => from ? _from = isoDate(picked) : _to = isoDate(picked));
  }

  Future<void> _export() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final files = ref.read(backupFilesProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final out = await api.exportCsv(
        filter: ExportFilter(
          vehicleId: _vehicleId,
          from: _from,
          to: _to,
          // Every kind selected means no filter (and future kinds included).
          kinds: _kinds.length == RecordKind.values.length
              ? const []
              : _kinds.toList(),
        ),
      );
      final name = 'rustybucket-${isoDate(DateTime.now())}.csv';
      final saved = await files.save(
        name,
        Uint8List.fromList(utf8.encode(out.csv)),
      );
      if (!saved) return;
      messenger.showSnackBar(SnackBar(content: Text(l.exportDone(out.rows))));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final vehicles = ref.watch(vehiclesProvider).value ?? const [];
    Widget dateField(String label, String? value, bool from, Key key) =>
        Expanded(
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              suffixIcon: value == null
                  ? null
                  : IconButton(
                      tooltip: l.clear,
                      icon: const Icon(Icons.clear),
                      onPressed: () =>
                          setState(() => from ? _from = null : _to = null),
                    ),
            ),
            child: InkWell(
              key: key,
              onTap: () => _pick(from),
              child: Text(
                value == null ? l.exportAnyDate : formatDate(context, value),
              ),
            ),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(l.exportCsv)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String?>(
            key: const Key('export_vehicle'),
            initialValue: _vehicleId,
            decoration: InputDecoration(labelText: l.vehicle),
            items: [
              DropdownMenuItem(value: null, child: Text(l.allVehicles)),
              for (final v in vehicles)
                DropdownMenuItem(value: v.id, child: Text(v.name)),
            ],
            onChanged: (id) => setState(() => _vehicleId = id),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              dateField(l.exportFrom, _from, true, const Key('export_from')),
              const SizedBox(width: 12),
              dateField(l.exportTo, _to, false, const Key('export_to')),
            ],
          ),
          const SizedBox(height: 24),
          Text(l.exportKinds, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final k in RecordKind.values)
                FilterChip(
                  key: Key('export_kind_${k.name}'),
                  avatar: Icon(recordKindIcon(k)),
                  label: Text(recordKindLabel(l, k)),
                  selected: _kinds.contains(k),
                  onSelected: (on) => setState(
                    () => on ? _kinds.add(k) : _kinds.remove(k),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(l.exportHint, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 24),
          FilledButton.icon(
            key: const Key('export_save'),
            onPressed: _busy || _kinds.isEmpty ? null : _export,
            icon: const Icon(Icons.file_download_outlined),
            label: Text(l.exportSave),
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
    );
  }
}
