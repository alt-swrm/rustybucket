import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../platform/biometric.dart';
import '../src/rust/api/vault.dart' as api;
import '../src/rust/vault.dart';

/// Where the app is in the vault lifecycle; drives which screen is shown.
sealed class VaultPhase {
  const VaultPhase();
}

class NotCreated extends VaultPhase {
  const NotCreated();
}

/// Another device removed this one from sync and asked it to erase its
/// data; the vault is gone. Shown once, then the app starts over.
class Erased extends VaultPhase {
  const Erased({required this.by});

  /// The name of the device that asked (may be empty).
  final String by;
}

class Locked extends VaultPhase {
  const Locked({required this.secretKind, required this.biometricEnabled});
  final SecretKind secretKind;
  final bool biometricEnabled;
}

/// Just created: unlocked, but the recovery code must be acknowledged first.
class ShowRecoveryCode extends VaultPhase {
  const ShowRecoveryCode(this.code);
  final String code;
}

/// Unlocked with the recovery code: the user must set a new PIN/password.
class MustResetSecret extends VaultPhase {
  const MustResetSecret();
}

class Unlocked extends VaultPhase {
  const Unlocked();
}

/// Overridable in tests to point at a temporary directory.
final vaultDirProvider = FutureProvider<String>((ref) async {
  final base = await getApplicationSupportDirectory();
  return '${base.path}${Platform.pathSeparator}vault';
});

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => const BiometricService(),
);

final vaultProvider = AsyncNotifierProvider<VaultController, VaultPhase>(
  VaultController.new,
);

/// All methods throw [CoreError] on failure; screens catch and localize it.
class VaultController extends AsyncNotifier<VaultPhase> {
  Future<String> get _dir => ref.read(vaultDirProvider.future);

  @override
  Future<VaultPhase> build() async {
    if (api.vaultIsUnlocked()) return const Unlocked();
    return _lockedPhase();
  }

  Future<VaultPhase> _lockedPhase() async {
    final dir = await _dir;
    final status = await api.vaultStatus(dir: dir);
    return switch (status) {
      VaultStatus_NotCreated() => switch (await api.vaultErasedNotice(
        dir: dir,
      )) {
        final notice? => await _erasedPhase(notice.by),
        null => const NotCreated(),
      },
      VaultStatus_Locked(:final secretKind, :final biometricEnabled) => Locked(
        secretKind: secretKind,
        biometricEnabled: biometricEnabled,
      ),
    };
  }

  Future<void> create(String secret, SecretKind kind) async {
    final code = await api.vaultCreate(
      dir: await _dir,
      secret: secret,
      kind: kind,
    );
    state = AsyncData(ShowRecoveryCode(code));
  }

  void acknowledgeRecoveryCode() => state = const AsyncData(Unlocked());

  Future<void> unlockWithSecret(String secret) async {
    await api.vaultUnlockWithSecret(dir: await _dir, secret: secret);
    await _dropStaleBiometricSlot();
    state = const AsyncData(Unlocked());
  }

  /// Throws [BiometricException] or [CoreError].
  Future<void> unlockWithBiometric(BiometricPromptText text) async {
    final key = await ref.read(biometricServiceProvider).unlock(text);
    await api.vaultUnlockWithBiometricKey(dir: await _dir, key: key);
    state = const AsyncData(Unlocked());
  }

  /// The platform key disappears when fingerprints change; the vault's slot is
  /// then useless, so remove it once we're unlocked by other means.
  Future<void> _dropStaleBiometricSlot() async {
    if (!api.vaultBiometricEnabled()) return;
    final s = await ref.read(biometricServiceProvider).status();
    if (!s.enrolled) await api.vaultDisableBiometric();
  }

  /// Creates the vault slot, then binds its key to biometrics. Undone if the
  /// user cancels the prompt.
  Future<void> enableBiometric(BiometricPromptText text) async {
    final key = await api.vaultEnableBiometric();
    try {
      await ref.read(biometricServiceProvider).enroll(key, text);
    } catch (_) {
      await api.vaultDisableBiometric();
      rethrow;
    }
  }

  Future<void> disableBiometric() async {
    await ref.read(biometricServiceProvider).disable();
    await api.vaultDisableBiometric();
  }

  Future<void> unlockWithRecoveryCode(String code) async {
    await api.vaultUnlockWithRecoveryCode(dir: await _dir, code: code);
    await _dropStaleBiometricSlot();
    state = const AsyncData(MustResetSecret());
  }

  Future<void> resetSecret(String secret, SecretKind kind) async {
    await api.vaultChangeSecret(newSecret: secret, kind: kind);
    state = const AsyncData(Unlocked());
  }

  Future<void> changeSecret(String secret, SecretKind kind) =>
      api.vaultChangeSecret(newSecret: secret, kind: kind);

  Future<String> regenerateRecoveryCode() => api.vaultRegenerateRecoveryCode();

  Future<void> lock() async {
    api.vaultLock();
    state = AsyncData(await _lockedPhase());
  }

  /// A sync found that this device was removed with a request to erase its
  /// data; the core has erased the vault.
  Future<void> erased() async => state = AsyncData(await _lockedPhase());

  /// The platform's biometric key for the vault goes too. Repeated until the
  /// notice is dismissed, in case the app stopped half-way.
  Future<VaultPhase> _erasedPhase(String by) async {
    try {
      await ref.read(biometricServiceProvider).disable();
    } catch (_) {
      // Best effort: the vault itself is gone already.
    }
    return Erased(by: by);
  }

  Future<void> dismissErased() async {
    await api.vaultDismissErasedNotice(dir: await _dir);
    state = const AsyncData(NotCreated());
  }
}
