import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/google_auth.dart';
import '../src/rust/api/sync.dart' as sync_api;
import '../src/rust/error.dart';
import 'data.dart';
import 'vault_controller.dart';

/// What the Sync screen and the settings tile show.
class SyncState {
  const SyncState({
    this.status,
    this.running = false,
    this.clockAheadMs = 0,
    this.googleSignIn = false,
    this.liveSyncs = 0,
  });

  final sync_api.SyncStatus? status;
  final bool running;

  /// From the last sync: how far another device's clock runs ahead (0 = fine).
  final int clockAheadMs;

  /// Google Drive on Android: Play Services needs the user before it hands
  /// out another token (access revoked, password changed).
  final bool googleSignIn;

  /// Counts syncs started by RustyLocker's change feed that brought data from
  /// another device; the home screen says so when it grows.
  final int liveSyncs;

  bool get inGroup => status?.inGroup ?? false;
  bool get onGoogleDrive => status?.backend == 'gdrive';
  bool get onLocker => status?.backend == 'locker';

  SyncState copyWith({
    sync_api.SyncStatus? status,
    bool? running,
    int? clockAheadMs,
    bool? googleSignIn,
    int? liveSyncs,
  }) => SyncState(
    status: status ?? this.status,
    running: running ?? this.running,
    clockAheadMs: clockAheadMs ?? this.clockAheadMs,
    googleSignIn: googleSignIn ?? this.googleSignIn,
    liveSyncs: liveSyncs ?? this.liveSyncs,
  );
}

final syncProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);

/// Runs sync while the app is unlocked: after unlock and when the app comes
/// back to the foreground, ~10 s after the last local edit, every 15 minutes,
/// and on "Sync now". On RustyLocker it also follows the server's change feed
/// while the app is in the foreground, and syncs as soon as another device
/// uploads.
class SyncController extends Notifier<SyncState> {
  static const editDelay = Duration(seconds: 10);
  static const interval = Duration(minutes: 15);

  /// Play Services tokens last an hour; a fresh one is fetched well before.
  static const tokenLifetime = Duration(minutes: 45);

  Timer? _debounce;
  Timer? _periodic;

  /// Bumped to end the running change-feed loop.
  int _watch = 0;
  String? _token;
  DateTime? _tokenAt;

  @override
  SyncState build() {
    ref.onDispose(stop);
    return const SyncState();
  }

  /// Reloads the status (connection, last sync, last error).
  Future<void> refresh() async {
    try {
      final status = await sync_api.syncStatus();
      state = state.copyWith(status: status);
    } catch (_) {
      // Locked: nothing to show.
    }
  }

  /// The vault was just unlocked: sync once, then periodically.
  Future<void> onUnlocked() async {
    await refresh();
    _periodic?.cancel();
    _periodic = Timer.periodic(interval, (_) => syncNow());
    if (state.inGroup) await syncNow();
    _startWatching();
  }

  /// Back in the foreground while still unlocked: catch up, then follow the
  /// change feed again.
  Future<void> resumed() async {
    if (_periodic == null) return; // locked meanwhile; unlocking syncs
    if (state.inGroup) await syncNow();
    _startWatching();
  }

  /// In the background: stop waiting on the server.
  void paused() => _watch++;

  /// RustyLocker only: waits for other devices' changes in a loop, one
  /// long-poll at a time, until stopped or the app leaves the group.
  void _startWatching() {
    if (!state.inGroup || !state.onLocker) return;
    _watchLoop(++_watch);
  }

  Future<void> _watchLoop(int run) async {
    int? cursor;
    var failures = 0;
    while (run == _watch && state.inGroup && state.onLocker) {
      try {
        final c = await sync_api.syncWaitForChanges(since: cursor);
        if (run != _watch) return;
        failures = 0;
        final changed = cursor != null && c.changed;
        cursor = c.cursor;
        if (changed) {
          var r = await syncNow();
          // A sync that was already running may have missed the change.
          while (r == null && state.running && run == _watch) {
            await Future<void>.delayed(const Duration(seconds: 1));
            r = await syncNow();
          }
          if (r != null && r.pulled > 0) {
            state = state.copyWith(liveSyncs: state.liveSyncs + 1);
          }
        }
      } catch (_) {
        // Offline or the server is down: try again later, less often.
        failures++;
        await Future<void>.delayed(Duration(seconds: min(300, 5 * failures)));
      }
    }
  }

  /// Locked or left the app: no more automatic syncs.
  void stop() {
    _watch++;
    _debounce?.cancel();
    _periodic?.cancel();
    _debounce = null;
    _periodic = null;
    _token = null;
    _tokenAt = null;
  }

  /// A local write happened; send it soon, batching quick successive edits.
  void localChange() {
    if (!state.inGroup) return;
    _debounce?.cancel();
    _debounce = Timer(editDelay, syncNow);
  }

  /// Hands the core a Google access token when it relies on the platform's
  /// (Android's Play Services; a no-op otherwise). [interactive] may show Google's consent screen.
  Future<void> _googleToken({
    bool fresh = false,
    bool interactive = false,
  }) async {
    if (state.status?.googlePlatformToken != true) return;
    final at = _tokenAt;
    if (!fresh &&
        !interactive &&
        _token != null &&
        at != null &&
        DateTime.now().difference(at) < tokenLifetime) {
      return;
    }
    if (fresh && _token != null) await clearGoogleToken(_token!);
    try {
      _token = await googleAccessToken(interactive: interactive);
    } on CoreError_Sync catch (e) {
      if (e.code == 'google_sign_in' || e.code == 'unauthorized') {
        state = state.copyWith(googleSignIn: true);
      }
      rethrow;
    }
    _tokenAt = DateTime.now();
    sync_api.syncSetGoogleToken(accessToken: _token!);
    if (state.googleSignIn) state = state.copyWith(googleSignIn: false);
  }

  /// Runs a core call that talks to the storage. On Google Drive (Android) it
  /// first makes sure the core has a token, and retries once with a fresh
  /// one if Google refused it.
  /// If this device was removed with a request to erase its data, the core
  /// has erased the vault by the time the call fails with `erased`: the app
  /// then leaves for the notice.
  Future<T> withAccess<T>(Future<T> Function() call) async {
    await _googleToken();
    try {
      try {
        return await call();
      } on CoreError_Sync catch (e) {
        if (e.code != 'token_expired' ||
            state.status?.googlePlatformToken != true) {
          rethrow;
        }
        await _googleToken(fresh: true);
        return await call();
      }
    } on CoreError_Sync catch (e) {
      if (e.code == 'erased') {
        stop();
        state = const SyncState();
        await ref.read(vaultProvider.notifier).erased();
      }
      rethrow;
    }
  }

  /// Google wants the user again (Android): shows the consent, then syncs.
  Future<void> googleSignInAgain() async {
    await _googleToken(interactive: true);
    await syncNow();
  }

  /// Downloads and uploads changes. Errors end up in the status (as the
  /// core records them); the result is null if nothing ran.
  Future<sync_api.SyncResult?> syncNow() async {
    if (state.running || !state.inGroup) return null;
    _debounce?.cancel();
    state = state.copyWith(running: true);
    sync_api.SyncResult? result;
    try {
      final r = await withAccess(sync_api.syncNow);
      result = r;
      if (r.pulled > 0) reloadData(ref);
      state = state.copyWith(clockAheadMs: r.clockAheadMs);
    } catch (_) {
      // Recorded as the last error; shown from the status.
    } finally {
      state = state.copyWith(running: false);
      await refresh();
    }
    return result;
  }

  /// After joining or starting a group: everything may have changed.
  Future<void> joined() async {
    reloadData(ref);
    await refresh();
    _startWatching();
  }
}
