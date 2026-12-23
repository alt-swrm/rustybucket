import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/google_auth.dart';
import '../../src/rust/api/sync.dart' as sync_api;
import '../../state/sync_controller.dart';
import '../../src/rust/error.dart';
import '../errors.dart';
import '../widgets/confirm.dart';
import '../widgets/progress.dart';
import 'connect_screen.dart';
import 'google_connect_screen.dart';
import 'join_screen.dart';
import 'locker_connect_screen.dart';
import 'pair_screen.dart';
import '../widgets/readable_width.dart';

Future<void> openSyncScreen(
  BuildContext context, {
  bool fromOnboarding = false,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => SyncScreen(fromOnboarding: fromOnboarding),
  ),
);

String formatSyncTime(BuildContext context, int unixMs) {
  final locale = Localizations.localeOf(context).toString();
  return DateFormat.yMMMd(locale)
      .add_Hm()
      .format(DateTime.fromMillisecondsSinceEpoch(unixMs));
}

/// Settings → Sync. From the first-vehicle screen it only offers joining: a
/// new device takes the group's data instead of starting its own.
class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key, this.fromOnboarding = false});

  final bool fromOnboarding;

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  Future<List<sync_api.SyncDevice>>? _devices;
  Future<List<sync_api.SyncEraseRequest>>? _erasures;
  late final Future<bool> _googleAvailable = googleDriveAvailable();

  @override
  void initState() {
    super.initState();
    ref.read(syncProvider.notifier).refresh();
  }

  SyncController get _sync => ref.read(syncProvider.notifier);
  bool get _google => ref.read(syncProvider).onGoogleDrive;
  bool get _locker => ref.read(syncProvider).onLocker;

  Future<List<sync_api.SyncDevice>> _fetchDevices() =>
      _sync.withAccess(sync_api.syncDevices);

  void _loadDevices() {
    final devices = _fetchDevices();
    final erasures = sync_api.syncEraseRequests();
    setState(() {
      _devices = devices;
      _erasures = erasures;
    });
  }

  void _toast(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  String _describe(AppLocalizations l, Object e) =>
      describeError(l, e, google: _google, locker: _locker);

  Future<bool> _connectGoogle({String? hint}) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => GoogleConnectScreen(loginHint: hint)),
    );
    await ref.read(syncProvider.notifier).refresh();
    return ok == true;
  }

  /// Google refused this device's access: sign in again, keeping the group.
  Future<void> _googleSignInAgain() async {
    final l = AppLocalizations.of(context);
    try {
      if (ref.read(syncProvider).status?.googlePlatformToken == true) {
        await _sync.googleSignInAgain();
      } else if (await _connectGoogle(
        hint: ref.read(syncProvider).status?.login,
      )) {
        await _sync.syncNow();
      }
      if (mounted) _loadDevices();
    } catch (e) {
      if (e is CoreError_Sync && e.code == 'cancelled') return;
      if (mounted) _toast(_describe(l, e));
    }
  }

  Future<bool> _connect({String? server, String? login}) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ConnectScreen(serverUrl: server, login: login),
      ),
    );
    await ref.read(syncProvider.notifier).refresh();
    return ok == true;
  }

  Future<bool> _connectLocker({String? server, String? login}) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LockerConnectScreen(serverUrl: server, login: login),
      ),
    );
    await ref.read(syncProvider.notifier).refresh();
    return ok == true;
  }

  Future<void> _startNew() async {
    final l = AppLocalizations.of(context);
    try {
      await withProgress(
        context,
        l.syncRunning,
        () => _sync.withAccess(sync_api.syncCreateGroup),
      );
      await ref.read(syncProvider.notifier).joined();
      _loadDevices();
      _toast(l.syncStarted);
    } catch (e) {
      await ref.read(syncProvider.notifier).refresh();
      _toast(_describe(l, e));
    }
  }

  Future<void> _join() async {
    final l = AppLocalizations.of(context);
    final code = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const JoinScreen()));
    if (code == null || !mounted) return;
    final info = sync_api.syncPairingInfo(code: code);
    if (!(ref.read(syncProvider).status?.connected ?? false)) {
      if (info.backend == 'gdrive') {
        _toast(l.syncSignInToJoinGoogle(info.login));
        if (!await _connectGoogle(hint: info.login)) return;
      } else if (info.backend == 'locker') {
        _toast(l.syncSignInToJoin(info.serverUrl));
        final joined = await _connectLocker(
          server: info.serverUrl,
          login: info.login,
        );
        if (!joined) return;
      } else {
        _toast(l.syncSignInToJoin(info.serverUrl));
        if (!await _connect(server: info.serverUrl, login: info.login)) return;
      }
      if (!mounted) return;
    }
    try {
      await withProgress(
        context,
        l.syncRunning,
        () => _sync.withAccess(() => sync_api.syncJoin(code: code)),
      );
      if (!mounted) return;
      final nav = Navigator.of(context);
      await ref.read(syncProvider.notifier).joined();
      if (widget.fromOnboarding) {
        // Back to the app, which now shows the group's vehicles.
        nav.popUntil((r) => r.isFirst);
      } else {
        _loadDevices();
        _toast(l.syncJoined);
      }
    } catch (e) {
      await ref.read(syncProvider.notifier).refresh();
      _toast(_describe(l, e));
    }
  }

  Future<void> _syncNow() async {
    await ref.read(syncProvider.notifier).syncNow();
    if (mounted) _loadDevices();
  }

  Future<void> _remove(sync_api.SyncDevice device) async {
    final l = AppLocalizations.of(context);
    final erase = await showDialog<bool>(
      context: context,
      builder: (_) => _RemoveDialog(
        name: device.name,
        backend: ref.read(syncProvider).status?.backend,
      ),
    );
    if (erase == null || !mounted) return;
    try {
      await withProgress(
        context,
        l.syncRunning,
        () => _sync.withAccess(
          () => sync_api.syncRemoveDevice(deviceId: device.id, erase: erase),
        ),
      );
      _toast(l.syncDeviceRemoved(device.name));
    } catch (e) {
      _toast(_describe(l, e));
    }
    await ref.read(syncProvider.notifier).refresh();
    if (mounted) _loadDevices();
  }

  Future<void> _disconnect() async {
    final l = AppLocalizations.of(context);
    final ok = await confirm(
      context,
      title: l.syncDisconnect,
      message: l.syncDisconnectConfirm,
      action: l.syncDisconnect,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await withProgress(context, l.syncRunning, sync_api.syncDisconnect);
    } catch (e) {
      _toast(_describe(l, e));
    }
    setState(() {
      _devices = null;
      _erasures = null;
    });
    await ref.read(syncProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sync = ref.watch(syncProvider);
    final status = sync.status;
    if (sync.inGroup && _devices == null) {
      _devices = _fetchDevices();
      _erasures = sync_api.syncEraseRequests();
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsSync)),
      body: SafeArea(
        child: status == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                // Rows keep their own 16 px insets.
                padding: readablePadding(context, side: 0, vertical: 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(l.syncIntro),
                  ),
                  const SizedBox(height: 8),
                  if (status.connected)
                    ListTile(
                      key: const Key('sync_account'),
                      leading: const Icon(Icons.cloud_outlined),
                      title: Text(
                        sync.onGoogleDrive
                            ? l.syncAccountGoogle(status.login ?? '')
                            : l.syncAccount(
                                status.login ?? '',
                                Uri.tryParse(status.serverUrl ?? '')?.host ??
                                    status.serverUrl ??
                                    '',
                              ),
                      ),
                      subtitle: status.deviceName == null
                          ? null
                          : Text(status.deviceName!),
                    ),
                  ...status.inGroup
                      ? _groupTiles(l, sync, status)
                      : _setupTiles(l, status),
                  if (status.connected)
                    ListTile(
                      key: const Key('sync_disconnect'),
                      leading: const Icon(Icons.logout),
                      title: Text(l.syncDisconnect),
                      onTap: _disconnect,
                    ),
                ],
              ),
      ),
    );
  }

  List<Widget> _setupTiles(AppLocalizations l, sync_api.SyncStatus status) => [
    if (!status.connected && !widget.fromOnboarding)
      ListTile(
        key: const Key('sync_connect'),
        leading: const Icon(Icons.cloud_sync_outlined),
        title: Text(l.syncConnect),
        subtitle: Text(l.syncConnectHint),
        onTap: _connect,
      ),
    if (!status.connected && !widget.fromOnboarding)
      ListTile(
        key: const Key('sync_connect_locker'),
        leading: const Icon(Icons.dns_outlined),
        title: Text(l.syncConnectLocker),
        subtitle: Text(l.syncConnectLockerHint),
        onTap: _connectLocker,
      ),
    if (!status.connected && !widget.fromOnboarding)
      FutureBuilder<bool>(
        future: _googleAvailable,
        builder: (context, snap) => snap.data != true
            ? const SizedBox.shrink()
            : ListTile(
                key: const Key('sync_connect_google'),
                leading: const Icon(Icons.add_to_drive),
                title: Text(l.syncConnectGoogle),
                subtitle: Text(l.syncConnectGoogleHint),
                onTap: _connectGoogle,
              ),
      ),
    if (status.connected && !widget.fromOnboarding)
      ListTile(
        key: const Key('sync_start_new'),
        leading: const Icon(Icons.cloud_upload_outlined),
        title: Text(l.syncStartNew),
        subtitle: Text(l.syncStartNewHint),
        onTap: _startNew,
      ),
    ListTile(
      key: const Key('sync_join'),
      leading: const Icon(Icons.qr_code_2),
      title: Text(l.syncJoinWithCode),
      subtitle: Text(l.syncJoinWithCodeHint),
      onTap: _join,
    ),
  ];

  List<Widget> _groupTiles(
    AppLocalizations l,
    SyncState sync,
    sync_api.SyncStatus status,
  ) {
    final theme = Theme.of(context);
    final lastSync = status.lastSyncAt;
    final error = status.lastError;
    return [
      ListTile(
        key: const Key('sync_status'),
        leading: sync.running
            ? const SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              )
            : Icon(
                error == null ? Icons.cloud_done_outlined : Icons.cloud_off,
                color: error == null ? null : theme.colorScheme.error,
              ),
        title: Text(
          sync.running
              ? l.syncRunning
              : lastSync == null
              ? l.syncNeverSynced
              : l.syncTileLastSync(formatSyncTime(context, lastSync.toInt())),
        ),
        subtitle: error == null || sync.running
            ? null
            : Text(
                describeSyncError(
                  l,
                  error,
                  google: sync.onGoogleDrive,
                  locker: sync.onLocker,
                ),
                style: TextStyle(color: theme.colorScheme.error),
              ),
      ),
      if (sync.onGoogleDrive &&
          !sync.running &&
          (sync.googleSignIn ||
              const {
                'unauthorized',
                'token_expired',
                'google_sign_in',
              }.contains(error)))
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('google_sign_in_again'),
              onPressed: _googleSignInAgain,
              icon: const Icon(Icons.login),
              label: Text(l.syncGoogleSignInAgain),
            ),
          ),
        ),
      if (sync.clockAheadMs > 0)
        ListTile(
          leading: Icon(Icons.schedule, color: theme.colorScheme.error),
          title: Text(l.syncClockWarning),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: const Key('sync_now'),
            onPressed: sync.running ? null : _syncNow,
            icon: const Icon(Icons.sync),
            label: Text(l.syncNow),
          ),
        ),
      ),
      ListTile(
        key: const Key('sync_pair'),
        leading: const Icon(Icons.qr_code_2),
        title: Text(l.syncPairDevice),
        subtitle: Text(l.syncPairDeviceHint),
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => const PairScreen())),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Text(
          l.syncDevices,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
      FutureBuilder<List<sync_api.SyncDevice>>(
        future: _devices,
        builder: (context, snap) {
          if (snap.hasError) {
            return ListTile(title: Text(_describe(l, snap.error!)));
          }
          final devices = snap.data;
          if (devices == null) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: LinearProgressIndicator(),
            );
          }
          return Column(
            children: [
              for (final d in devices)
                ListTile(
                  leading: Icon(
                    d.platform == 'android' ? Icons.smartphone : Icons.computer,
                  ),
                  title: Text(d.name),
                  subtitle: Text(
                    d.isThisDevice
                        ? l.syncThisDevice
                        : l.syncTileLastSync(
                            formatSyncTime(context, d.lastSync),
                          ),
                  ),
                  trailing: d.isThisDevice
                      ? null
                      : IconButton(
                          key: Key('sync_remove_${d.id}'),
                          tooltip: l.syncRemoveDevice,
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: sync.running ? null : () => _remove(d),
                        ),
                ),
            ],
          );
        },
      ),
      FutureBuilder<List<sync_api.SyncEraseRequest>>(
        future: _erasures,
        builder: (context, snap) {
          final requests = snap.data ?? const [];
          if (requests.isEmpty) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  l.syncRemovedDevices,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              for (final r in requests)
                ListTile(
                  key: Key('sync_erase_${r.id}'),
                  leading: Icon(
                    r.erasedAt == null
                        ? Icons.hourglass_empty
                        : Icons.delete_sweep_outlined,
                  ),
                  title: Text(r.name),
                  subtitle: Text(switch (r.erasedAt) {
                    final at? => l.syncErasedOn(
                      formatSyncTime(context, at.toInt()),
                    ),
                    null when sync.onGoogleDrive => l.syncEraseWaiting,
                    null => l.syncEraseWaitingNextcloud,
                  }),
                ),
            ],
          );
        },
      ),
    ];
  }
}

/// Confirms removing a device; resolves to whether to erase its data, or
/// null when cancelled.
class _RemoveDialog extends StatefulWidget {
  const _RemoveDialog({required this.name, required this.backend});

  final String name;

  /// `webdav`, `locker` or `gdrive`.
  final String? backend;

  @override
  State<_RemoveDialog> createState() => _RemoveDialogState();
}

class _RemoveDialogState extends State<_RemoveDialog> {
  bool _erase = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = widget.name;
    final message = switch ((_erase, widget.backend)) {
      (false, 'gdrive') => l.syncRemoveDeviceConfirmGoogle(name),
      (false, 'locker') => l.syncRemoveDeviceConfirmLocker(name),
      (false, _) => l.syncRemoveDeviceConfirm(name),
      (true, 'gdrive') => l.syncRemoveDeviceEraseConfirmGoogle(name),
      (true, 'locker') => l.syncRemoveDeviceEraseConfirmLocker(name),
      (true, _) => l.syncRemoveDeviceEraseConfirm(name),
    };
    return AlertDialog(
      title: Text(l.syncRemoveDeviceTitle(name)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              key: const Key('sync_remove_erase'),
              value: _erase,
              onChanged: (v) => setState(() => _erase = v ?? false),
              title: Text(l.syncRemoveEraseOption),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            Text(message),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('sync_remove_confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(context, _erase),
          child: Text(l.syncRemove),
        ),
      ],
    );
  }
}
