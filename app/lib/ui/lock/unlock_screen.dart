import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/biometric.dart';
import '../../src/rust/vault.dart';
import '../../state/vault_controller.dart';
import '../errors.dart';
import 'lock_scaffold.dart';

class UnlockScreen extends ConsumerStatefulWidget {
  const UnlockScreen({
    super.key,
    required this.secretKind,
    this.biometricEnabled = false,
  });

  final SecretKind secretKind;

  /// The vault has a biometric slot; usable only if the platform key still exists.
  final bool biometricEnabled;

  @override
  ConsumerState<UnlockScreen> createState() => _UnlockScreenState();
}

class _UnlockScreenState extends ConsumerState<UnlockScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  bool _useRecovery = false;
  bool _busy = false;
  bool _biometricReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.biometricEnabled) _initBiometric();
  }

  Future<void> _initBiometric() async {
    final s = await ref.read(biometricServiceProvider).status();
    if (!mounted || !(s.available && s.enrolled)) return;
    setState(() => _biometricReady = true);
    _unlockWithBiometric(); // offer it right away; cancel falls back to PIN
  }

  Future<void> _unlockWithBiometric() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(vaultProvider.notifier)
          .unlockWithBiometric(
            BiometricPromptText(
              title: l.unlockTitle,
              subtitle: l.biometricPromptSubtitle,
              cancel: l.usePinInstead,
            ),
          );
    } on BiometricException catch (e) {
      if (!mounted) return;
      setState(() {
        switch (e.error) {
          case BiometricError.cancelled:
            break;
          case BiometricError.invalidated || BiometricError.notEnrolled:
            _biometricReady = false;
            _error = l.biometricInvalidated;
          case BiometricError.lockout:
            _error = l.biometricLockout;
          case BiometricError.unavailable || BiometricError.failed:
            _error = l.biometricFailed;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_input.text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final vault = ref.read(vaultProvider.notifier);
    try {
      if (_useRecovery) {
        await vault.unlockWithRecoveryCode(_input.text);
      } else {
        await vault.unlockWithSecret(_input.text);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = describeError(AppLocalizations.of(context), e));
        _input.clear();
        _focus.requestFocus();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isPin = widget.secretKind == SecretKind.pin && !_useRecovery;
    final label = _useRecovery
        ? l.enterRecoveryCode
        : (isPin ? l.enterPin : l.enterPassword);
    return LockScaffold(
      title: l.unlockTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('unlock_input'),
            controller: _input,
            focusNode: _focus,
            autofocus: true,
            obscureText: !_useRecovery,
            // readOnly rather than disabled: keeps focus for the next attempt.
            readOnly: _busy,
            keyboardType: isPin
                ? TextInputType.number
                : TextInputType.visiblePassword,
            inputFormatters: isPin
                ? [FilteringTextInputFormatter.digitsOnly]
                : null,
            textCapitalization: _useRecovery
                ? TextCapitalization.characters
                : TextCapitalization.none,
            decoration: InputDecoration(labelText: label, errorText: _error),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('unlock_button'),
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l.unlock),
          ),
          if (_biometricReady && !_useRecovery) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('unlock_biometric'),
              onPressed: _busy ? null : _unlockWithBiometric,
              icon: const Icon(Icons.fingerprint),
              label: Text(l.useFingerprint),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy
                ? null
                : () => setState(() {
                    _useRecovery = !_useRecovery;
                    _input.clear();
                    _focus.requestFocus();
                    _error = null;
                  }),
            child: Text(_useRecovery ? l.useSecretInstead : l.forgotSecret),
          ),
        ],
      ),
    );
  }
}
