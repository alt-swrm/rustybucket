import 'package:flutter/services.dart';

enum BiometricError {
  cancelled,
  lockout,
  invalidated,
  notEnrolled,
  unavailable,
  failed,
}

class BiometricException implements Exception {
  const BiometricException(this.error, [this.details]);
  final BiometricError error;
  final String? details;

  @override
  String toString() => 'BiometricException($error, $details)';
}

/// Strings shown in the system biometric prompt.
class BiometricPromptText {
  const BiometricPromptText({
    required this.title,
    this.subtitle,
    required this.cancel,
  });
  final String title;
  final String? subtitle;
  final String cancel;

  Map<String, Object?> toArgs() => {
    'title': title,
    'subtitle': subtitle,
    'cancel': cancel,
  };
}

/// Dart side of `BiometricChannel.kt`. On platforms without the channel
/// (Linux desktop, tests) biometrics simply report as unavailable.
class BiometricService {
  const BiometricService();

  static const _channel = MethodChannel('rustybucket/biometric');

  /// (hardware + enrolled finger available, our key currently stored)
  Future<({bool available, bool enrolled})> status() async {
    try {
      final m = await _channel.invokeMapMethod<String, bool>('status');
      return (
        available: m?['available'] ?? false,
        enrolled: m?['enrolled'] ?? false,
      );
    } on MissingPluginException {
      return (available: false, enrolled: false);
    }
  }

  /// Encrypts [secret] with a biometric-bound key after a successful prompt.
  Future<void> enroll(Uint8List secret, BiometricPromptText text) =>
      _call('enroll', {'secret': secret, ...text.toArgs()});

  /// Prompts and returns the stored secret.
  Future<Uint8List> unlock(BiometricPromptText text) async =>
      (await _call<Uint8List>('unlock', text.toArgs()))!;

  Future<void> disable() async {
    try {
      await _channel.invokeMethod<void>('disable');
    } on MissingPluginException {
      // Nothing stored on this platform.
    }
  }

  Future<T?> _call<T>(String method, Map<String, Object?> args) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      throw const BiometricException(BiometricError.unavailable);
    } on PlatformException catch (e) {
      throw BiometricException(switch (e.code) {
        'cancelled' => BiometricError.cancelled,
        'lockout' => BiometricError.lockout,
        'invalidated' => BiometricError.invalidated,
        'not_enrolled' => BiometricError.notEnrolled,
        'unavailable' => BiometricError.unavailable,
        _ => BiometricError.failed,
      }, e.message);
    }
  }
}
