import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/files.dart';
import '../../src/rust/api/backup.dart' as backup_api;
import '../../src/rust/backup.dart';
import '../../src/rust/error.dart';
import '../../state/data.dart';
import '../errors.dart';
import '../widgets/confirm.dart';
import '../widgets/progress.dart';

const minBackupPasswordLength = 8;

/// Settings → Create backup. Shows its outcome in a snackbar.
Future<void> createBackup(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final password = await showDialog<String>(
    context: context,
    builder: (_) => const _PasswordDialog(confirm: true),
  );
  if (password == null || !context.mounted) return;
  final files = ref.read(backupFilesProvider);
  final work = await files.workDir();
  final tmp =
      '$work${Platform.pathSeparator}export-${DateTime.now().microsecondsSinceEpoch}.rbbak';
  try {
    if (!context.mounted) return;
    await withProgress(context, l.backupCreating, () {
      return backup_api.backupExport(
        password: password,
        outPath: tmp,
        workDir: work,
      );
    });
    final name = 'rustybucket-${isoDate(DateTime.now())}.rbbak';
    final saved = await files.save(name, await File(tmp).readAsBytes());
    if (saved) messenger.showLatest(SnackBar(content: Text(l.backupSaved)));
  } catch (e) {
    messenger.showLatest(SnackBar(content: Text(describeError(l, e))));
  } finally {
    deleteQuietly(tmp);
  }
}

/// Pick → password → summary + mode → restore. Returns true if data changed.
/// With [replaceOnly] (first run, empty vault) the mode choice is skipped.
Future<bool> restoreBackup(
  BuildContext context,
  WidgetRef ref, {
  bool replaceOnly = false,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final files = ref.read(backupFilesProvider);
  final path = await files.pick();
  if (path == null || !context.mounted) return false;
  final work = await files.workDir();

  BackupInfo? info;
  late String password;
  String? passwordError;
  while (info == null) {
    if (!context.mounted) return false;
    final error = passwordError;
    final entered = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(confirm: false, error: error),
    );
    if (entered == null || !context.mounted) return false;
    password = entered;
    try {
      info = await withProgress(context, l.backupChecking, () {
        return backup_api.backupInspect(
          path: path,
          password: entered,
          workDir: work,
        );
      });
    } on CoreError_WrongCredentials {
      // Shown inside the dialog when it reopens, not as a (queued) snackbar.
      passwordError = l.backupWrongPassword;
    } catch (e) {
      // Not a backup, damaged, or from a newer app version: asking again won't help.
      messenger.showLatest(SnackBar(content: Text(describeError(l, e))));
      return false;
    }
  }
  if (!context.mounted) return false;

  final mode = replaceOnly
      ? RestoreMode.replace
      : await showDialog<RestoreMode>(
          context: context,
          builder: (_) => _RestoreModeDialog(info: info!),
        );
  if (mode == null || !context.mounted) return false;
  if (mode == RestoreMode.replace && !replaceOnly) {
    final ok = await confirm(
      context,
      title: l.restoreReplaceConfirmTitle,
      message: l.restoreReplaceConfirm,
      action: l.restoreReplace,
      destructive: true,
    );
    if (!ok || !context.mounted) return false;
  }
  try {
    final summary = await withProgress(context, l.backupRestoring, () {
      return backup_api.backupRestore(
        path: path,
        password: password,
        workDir: work,
        mode: mode,
      );
    });
    invalidateData(ref);
    messenger.showLatest(
      SnackBar(content: Text(l.restoreDone(summary.recordsAfter.toInt()))),
    );
    return true;
  } catch (e) {
    messenger.showLatest(SnackBar(content: Text(describeError(l, e))));
    return false;
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.confirm, this.error});

  /// Creating a backup: ask twice and enforce the minimum length.
  final bool confirm;

  /// Shown under the field, e.g. after a wrong password.
  final String? error;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _second = TextEditingController();

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) Navigator.pop(context, _first.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(
        widget.confirm ? l.backupPasswordTitle : l.backupEnterPassword,
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.confirm) Text(l.backupPasswordHint),
            TextFormField(
              key: const Key('backup_password'),
              controller: _first,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l.enterPassword,
                errorText: widget.error,
              ),
              validator: (v) {
                final len = (v ?? '').characters.length;
                if (widget.confirm && len < minBackupPasswordLength) {
                  return l.passwordTooShort(minBackupPasswordLength);
                }
                return len == 0 ? l.invalidEmptyPassword : null;
              },
              onFieldSubmitted: widget.confirm ? null : (_) => _submit(),
            ),
            if (widget.confirm)
              TextFormField(
                key: const Key('backup_password_repeat'),
                controller: _second,
                obscureText: true,
                decoration: InputDecoration(labelText: l.repeatPassword),
                validator: (v) => v == _first.text ? null : l.secretsDontMatch,
                onFieldSubmitted: (_) => _submit(),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('backup_password_ok'),
          onPressed: _submit,
          child: Text(l.continueAction),
        ),
      ],
    );
  }
}

class _RestoreModeDialog extends StatelessWidget {
  const _RestoreModeDialog({required this.info});
  final BackupInfo info;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).toString();
    final when = DateFormat.yMMMd(locale)
        .add_Hm()
        .format(DateTime.fromMillisecondsSinceEpoch(info.createdAt.toInt()));
    return AlertDialog(
      title: Text(l.restoreTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.backupSummary(when, info.vehicles.toInt(), info.records.toInt()),
          ),
          const SizedBox(height: 16),
          ListTile(
            key: const Key('restore_merge'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.merge),
            title: Text(l.restoreMerge),
            subtitle: Text(l.restoreMergeHint),
            onTap: () => Navigator.pop(context, RestoreMode.merge),
          ),
          ListTile(
            key: const Key('restore_replace'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.restore),
            title: Text(l.restoreReplace),
            subtitle: Text(l.restoreReplaceHint),
            onTap: () => Navigator.pop(context, RestoreMode.replace),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
      ],
    );
  }
}

extension on ScaffoldMessengerState {
  /// Replaces any visible snackbar instead of queueing behind it, so the
  /// outcome of the latest action shows immediately.
  void showLatest(SnackBar bar) {
    hideCurrentSnackBar();
    showSnackBar(bar);
  }
}
