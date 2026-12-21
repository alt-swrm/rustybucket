import 'dart:async';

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
  });

  final sync_api.SyncStatus? status;
  final bool running;

  /// From the last sync: how far another device's clock runs ahead (0 = fine).
  final int clockAheadMs;

  /// Google Drive on Android: Play Services needs the user before it hands
  /// out another token (access revoked, password changed).
  final bool googleSignIn;

  bool get inGroup => status?.inGroup ?? false;
  bool get onGoogleDrive => status?.backend == 'gdrive';

  SyncState copyWith({
    sync_api.SyncStatus? status,
    bool? running,
    int? clockAheadMs,
    bool? googleSignIn,
  }) => SyncState(
    status: status ?? this.status,
    running: running ?? this.running,
    clockAheadMs: clockAheadMs ?? this.clockAheadMs,
    googleSignIn: googleSignIn ?? this.googleSignIn,
  );
}

final syncProvider = NotifierProvider<SyncController, SyncState>(
  SyncController.new,
);

/// Runs sync while the app is unlocked: after unlock, ~10 s after the
/// last local edit, every 15 minutes, and on "Sync now".
class SyncController extends Notifier<SyncState> {
  static const editDelay = Duration(seconds: 10);
  static const interval = Duration(minutes: 15);

  /// Play Services tokens last an hour; a fresh one is fetched well before.
  static const tokenLifetime = Duration(minutes: 45);

  Timer? _debounce;
  Timer? _periodic;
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
  }

  /// Locked or left the app: no more automatic syncs.
  void stop() {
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
  }
}
