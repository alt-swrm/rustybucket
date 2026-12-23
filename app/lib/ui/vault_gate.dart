import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/gen/app_localizations.dart';
import '../src/rust/api/settings.dart' as settings_api;
import '../src/rust/api/vault.dart' as vault_api;
import '../state/sync_controller.dart';
import '../state/vault_controller.dart';
import 'errors.dart';
import 'home_shell.dart';
import 'lock/erased_screen.dart';
import 'lock/recovery_code_screen.dart';
import 'lock/setup_screen.dart';
import 'lock/unlock_screen.dart';

/// Root navigator; cleared on lock so no screen with data stays above the lock screen.
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Shows the lock flow until the vault is unlocked, then the app. Also locks
/// after the app has been in the background longer than the auto-lock timeout.
class VaultGate extends ConsumerStatefulWidget {
  const VaultGate({super.key});

  @override
  ConsumerState<VaultGate> createState() => _VaultGateState();
}

class _VaultGateState extends ConsumerState<VaultGate> {
  late final AppLifecycleListener _lifecycle;
  DateTime? _hiddenAt;
  int _timeoutSecs = 60;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _onHide() async {
    if (!vault_api.vaultIsUnlocked()) return;
    _hiddenAt = DateTime.now();
    ref.read(syncProvider.notifier).paused();
    try {
      _timeoutSecs = await settings_api.getAutoLockSecs();
    } catch (_) {
      _timeoutSecs = 0; // can't read the setting: err on the safe side
    }
    if (_timeoutSecs == 0) await ref.read(vaultProvider.notifier).lock();
  }

  Future<void> _onShow() async {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    if (hiddenAt == null || !vault_api.vaultIsUnlocked()) return;
    if (DateTime.now().difference(hiddenAt).inSeconds >= _timeoutSecs) {
      await ref.read(vaultProvider.notifier).lock();
    } else {
      await ref.read(syncProvider.notifier).resumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(vaultProvider, (prev, next) {
      final gone = next.value is Locked || next.value is Erased;
      if (gone && prev?.value is! Locked && prev?.value is! Erased) {
        rootNavigatorKey.currentState?.popUntil((r) => r.isFirst);
      }
    });
    final phase = ref.watch(vaultProvider);
    return switch (phase) {
      AsyncData(:final value) => switch (value) {
        NotCreated() => const SetupScreen(),
        Erased(:final by) => ErasedScreen(
          by: by,
          onDone: ref.read(vaultProvider.notifier).dismissErased,
        ),
        Locked(:final secretKind, :final biometricEnabled) => UnlockScreen(
          secretKind: secretKind,
          biometricEnabled: biometricEnabled,
        ),
        ShowRecoveryCode(:final code) => RecoveryCodeScreen(
          code: code,
          onDone: ref.read(vaultProvider.notifier).acknowledgeRecoveryCode,
        ),
        MustResetSecret() => const ResetSecretScreen(),
        Unlocked() => const HomeShell(),
      },
      AsyncError(:final error) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(describeError(AppLocalizations.of(context), error)),
          ),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }
}
