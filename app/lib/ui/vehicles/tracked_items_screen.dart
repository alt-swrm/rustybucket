import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/tracking.dart' as api;
import '../../src/rust/domain/tracking.dart';
import '../../src/rust/domain/vehicle.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../format.dart';

/// A vehicle's tracked items (tyre sets, roof rack): list, add, edit.
class TrackedItemsScreen extends ConsumerWidget {
  const TrackedItemsScreen({super.key, required this.vehicle});

  final Vehicle vehicle;

  Future<void> _quickAdd(
    BuildContext context,
    WidgetRef ref,
    String name,
    String? slot,
  ) async {
    final l = AppLocalizations.of(context);
    try {
      await api.createTrackedItem(
        vehicleId: vehicle.id,
        input: TrackedItemInput(name: name, slot: slot, initialDistance: 0),
      );
      invalidateData(ref);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(describeError(l, e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final items = ref.watch(trackedItemsProvider(vehicle.id));
    final unit = unitLabel(l, vehicle.distanceUnit);
    // Common items not added yet, one tap each.
    List<(String, String?)> suggestions(List<TrackedItem> have) {
      final names = {for (final t in have) t.name.toLowerCase()};
      return [
        (l.suggestSummerTyres, l.slotTyres),
        (l.suggestWinterTyres, l.slotTyres),
        (l.suggestRoofRack, null),
      ].where((s) => !names.contains(s.$1.toLowerCase())).toList();
    }

    return Scaffold(
      appBar: AppBar(title: Text('${l.trackedItems} · ${vehicle.name}')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_tracked_item'),
        onPressed: () => openTrackedItemEditor(context, vehicle),
        icon: const Icon(Icons.add),
        label: Text(l.addTrackedItem),
      ),
      body: switch (items) {
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            if (suggestions(value).isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (value.isEmpty) ...[
                      Text(l.trackedItemsEmpty),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (name, slot) in suggestions(value))
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: Text(name),
                            onPressed: () =>
                                _quickAdd(context, ref, name, slot),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            for (final t in value)
              ListTile(
                title: Text(t.name),
                subtitle: Text(
                  [
                    ?t.slot,
                    if (t.initialDistance > 0)
                      l.beforeApp(formatInt(context, t.initialDistance), unit),
                    if (t.archived) l.archived,
                  ].join(' · '),
                ),
                enabled: !t.archived,
                onTap: () => openTrackedItemEditor(context, vehicle, item: t),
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

Future<void> openTrackedItemEditor(
  BuildContext context,
  Vehicle vehicle, {
  TrackedItem? item,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => TrackedItemEditor(vehicle: vehicle, item: item),
  ),
);

enum _Action { archive, delete }

class TrackedItemEditor extends ConsumerStatefulWidget {
  const TrackedItemEditor({super.key, required this.vehicle, this.item});

  final Vehicle vehicle;
  final TrackedItem? item;

  @override
  ConsumerState<TrackedItemEditor> createState() => _TrackedItemEditorState();
}

class _TrackedItemEditorState extends ConsumerState<TrackedItemEditor> {
  final _form = GlobalKey<FormState>();
  late final TrackedItem? _t = widget.item;
  late final _name = TextEditingController(text: _t?.name);
  late final _slot = TextEditingController(text: _t?.slot);
  late final _initial = TextEditingController(
    text: (_t?.initialDistance ?? 0) > 0 ? '${_t!.initialDistance}' : '',
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _slot.dispose();
    _initial.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final l = AppLocalizations.of(context);
    final input = TrackedItemInput(
      name: _name.text,
      slot: _slot.text,
      initialDistance: parseInt(_initial.text) ?? 0,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_t == null) {
        await api.createTrackedItem(vehicleId: widget.vehicle.id, input: input);
      } else {
        await api.updateTrackedItem(id: _t.id, input: input);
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
          await api.setTrackedItemArchived(id: t.id, archived: !t.archived);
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
          await api.deleteTrackedItem(id: t.id);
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_t == null ? l.addTrackedItem : l.editTrackedItem),
        actions: [
          TextButton(
            key: const Key('item_save'),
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
              key: const Key('item_name'),
              controller: _name,
              autofocus: _t == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l.vehicleName),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? l.invalidEmptyName : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('item_slot'),
              controller: _slot,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l.trackedItemSlot,
                helperText: l.trackedItemSlotHint,
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _initial,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: l.initialDistance(unit)),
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
