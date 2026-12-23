import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/biometric.dart';
import '../../platform/notifications.dart';
import '../../src/rust/api/settings.dart' as settings_api;
import '../../src/rust/api/system.dart';
import '../../src/rust/api/vault.dart' as vault_api;
import '../../state/data.dart';
import '../../state/sync_controller.dart';
import '../../state/vault_controller.dart';
import '../backup/backup_flows.dart';
import '../export/export_screen.dart';
import '../errors.dart';
import '../lock/recovery_code_screen.dart';
import '../lock/secret_form.dart';
import '../sync/sync_screen.dart';
import '../vehicles/vehicles_screen.dart';

final coreInfoProvider = FutureProvider<CoreInfo>((ref) => coreInfo());

/// (device supports strong biometrics, vault unlock by fingerprint is on)
final _biometricProvider = FutureProvider<({bool available, bool enabled})>((
  ref,
) async {
  final s = await ref.read(biometricServiceProvider).status();
  return (
    available: s.available,
    enabled: vault_api.vaultBiometricEnabled() && s.enrolled,
  );
});

final _autoLockProvider = FutureProvider<int>(
  (ref) => settings_api.getAutoLockSecs(),
);

const _autoLockChoices = [0, 30, 60, 300, 900];

final _mileageReminderProvider = FutureProvider<int>(
  (ref) => settings_api.getMileageReminderDays(),
);

final _notificationsProvider = FutureProvider<bool>(
  (ref) => ReminderNotifications.instance.enabled(),
);

const _reminderChoices = [0, 14, 30, 60, 90];

String _reminderLabel(AppLocalizations l, int days) =>
    days == 0 ? l.reminderOff : l.afterDays(days);

String _autoLockLabel(AppLocalizations l, int secs) => switch (secs) {
  0 => l.autoLockImmediately,
  < 60 => l.autoLockSeconds(secs),
  _ => l.autoLockMinutes(secs ~/ 60),
};

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final info = ref.watch(coreInfoProvider);
    return ListView(
      children: [
        ListTile(
          key: const Key('open_vehicles'),
          leading: const Icon(Icons.directions_car_outlined),
          title: Text(l.vehicles),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const VehiclesScreen()),
          ),
        ),
        _SectionHeader(l.settingsReminders),
        ListTile(
          key: const Key('mileage_reminder'),
          leading: const Icon(Icons.speed),
          title: Text(l.mileageReminder),
          subtitle: Text(
            _reminderLabel(l, ref.watch(_mileageReminderProvider).value ?? 30),
          ),
          onTap: () => _pickReminder(context, ref),
        ),
        if (ReminderNotifications.instance.supported)
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined),
            title: Text(l.notifications),
            subtitle: Text(l.notificationsHint),
            value: ref.watch(_notificationsProvider).value ?? false,
            onChanged: (on) async {
              await ReminderNotifications.instance.setEnabled(on);
              ref.invalidate(_notificationsProvider);
              // Reschedules through the home screen's listener.
              ref.invalidate(remindersProvider);
            },
          ),
        _SectionHeader(l.settingsSync),
        _SyncTile(),
        _SectionHeader(l.settingsBackup),
        ListTile(
          key: const Key('create_backup'),
          leading: const Icon(Icons.save_alt),
          title: Text(l.createBackup),
          subtitle: Text(l.createBackupHint),
          onTap: () => createBackup(context, ref),
        ),
        ListTile(
          key: const Key('restore_backup'),
          leading: const Icon(Icons.settings_backup_restore),
          title: Text(l.restoreFromBackup),
          subtitle: Text(l.restoreFromBackupHint),
          onTap: () => restoreBackup(context, ref),
        ),
        ListTile(
          key: const Key('export_csv'),
          leading: const Icon(Icons.table_view_outlined),
          title: Text(l.exportCsv),
          subtitle: Text(l.exportCsvHint),
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const ExportScreen())),
        ),
        _SectionHeader(l.settingsSecurity),
        ...switch (ref.watch(_biometricProvider).value) {
          (available: true, :final enabled) => [
            SwitchListTile(
              key: const Key('biometric_switch'),
              secondary: const Icon(Icons.fingerprint),
              title: Text(l.unlockWithFingerprint),
              value: enabled,
              onChanged: (v) => _toggleBiometric(context, ref, v),
            ),
          ],
          _ => const <Widget>[],
        },
        ListTile(
          leading: const Icon(Icons.timer_outlined),
          title: Text(l.autoLock),
          subtitle: Text(
            _autoLockLabel(l, ref.watch(_autoLockProvider).value ?? 60),
          ),
          onTap: () => _pickAutoLock(context, ref),
        ),
        ListTile(
          leading: const Icon(Icons.password),
          title: Text(l.changeSecret),
          onTap: () => _changeSecret(context, ref),
        ),
        ListTile(
          leading: const Icon(Icons.key),
          title: Text(l.newRecoveryCode),
          subtitle: Text(l.newRecoveryCodeHint),
          onTap: () => _regenerateRecovery(context, ref),
        ),
        _SectionHeader(l.settingsAbout),
        ...info.when(
          data: (i) => [
            ListTile(
              title: Text(l.aboutCoreVersion),
              trailing: Text(i.coreVersion),
            ),
            if (i.commit.isNotEmpty)
              ListTile(title: Text(l.aboutCommit), trailing: Text(i.commit)),
            ListTile(
              title: Text(l.aboutSqlcipherVersion),
              trailing: Text(i.sqlcipherVersion),
            ),
            ListTile(
              title: Text(l.aboutSchemaVersion),
              trailing: Text('${i.schemaVersion}'),
            ),
          ],
          loading: () => [const LinearProgressIndicator()],
          error: (e, _) => [ListTile(title: Text(describeError(l, e)))],
        ),
      ],
    );
  }

  Future<void> _toggleBiometric(
    BuildContext context,
    WidgetRef ref,
    bool enable,
  ) async {
    final l = AppLocalizations.of(context);
    final vault = ref.read(vaultProvider.notifier);
    try {
      if (enable) {
        await vault.enableBiometric(
          BiometricPromptText(
            title: l.enableFingerprintTitle,
            subtitle: l.biometricPromptSubtitle,
            cancel: l.cancel,
          ),
        );
      } else {
        await vault.disableBiometric();
      }
    } on BiometricException catch (e) {
      if (e.error != BiometricError.cancelled && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.biometricFailed)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(describeError(l, e))));
      }
    }
    ref.invalidate(_biometricProvider);
  }

  Future<void> _pickAutoLock(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final current = ref.read(_autoLockProvider).value ?? 60;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.autoLock),
        children: [
          RadioGroup<int>(
            groupValue: current,
            onChanged: (v) => Navigator.pop(ctx, v),
            child: Column(
              children: [
                for (final s in _autoLockChoices)
                  RadioListTile<int>(
                    value: s,
                    title: Text(_autoLockLabel(l, s)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    await settings_api.setAutoLockSecs(secs: picked);
    ref.invalidate(_autoLockProvider);
  }

  Future<void> _pickReminder(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final current = ref.read(_mileageReminderProvider).value ?? 30;
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l.mileageReminder),
        children: [
          RadioGroup<int>(
            groupValue: current,
            onChanged: (v) => Navigator.pop(ctx, v),
            child: Column(
              children: [
                for (final d in _reminderChoices)
                  RadioListTile<int>(
                    value: d,
                    title: Text(_reminderLabel(l, d)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked == null) return;
    await settings_api.setMileageReminderDays(days: picked);
    ref.invalidate(_mileageReminderProvider);
    ref.invalidate(remindersProvider);
  }

  void _changeSecret(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: Text(l.changeSecret)),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: SecretForm(
                  submitLabel: l.save,
                  onSubmit: (secret, kind) async {
                    await ref
                        .read(vaultProvider.notifier)
                        .changeSecret(secret, kind);
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(l.secretChanged)));
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _regenerateRecovery(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l.newRecoveryCode),
        content: Text(l.newRecoveryCodeConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.continueAction),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      final code = await ref
          .read(vaultProvider.notifier)
          .regenerateRecoveryCode();
      if (!context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (ctx) =>
              RecoveryCodeScreen(code: code, onDone: () => Navigator.pop(ctx)),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(describeError(l, e))));
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _SyncTile extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final sync = ref.watch(syncProvider);
    final status = sync.status;
    final error = status?.lastError;
    final last = status?.lastSyncAt;
    return ListTile(
      key: const Key('open_sync'),
      leading: Icon(
        error != null && sync.inGroup ? Icons.sync_problem : Icons.sync,
      ),
      title: Text(l.settingsSync),
      subtitle: Text(switch (status) {
        _ when !sync.inGroup => l.syncTileNotSetUp,
        _ when sync.running => l.syncRunning,
        _ when error != null => describeSyncError(
          l,
          error,
          google: sync.onGoogleDrive,
          locker: sync.onLocker,
        ),
        _ when last != null => l.syncTileLastSync(
          formatSyncTime(context, last.toInt()),
        ),
        _ => l.syncNeverSynced,
      }),
      onTap: () => openSyncScreen(context),
    );
  }
}
