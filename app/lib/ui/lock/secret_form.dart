import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/vault.dart';
import '../errors.dart';

/// Minimums mirror the Rust validation (vault::MIN_PIN_LEN / MIN_PASSWORD_LEN).
const minPinLength = 6;
const minPasswordLength = 8;

/// Choose PIN or password, enter it twice, submit. Used for setup and changes.
class SecretForm extends StatefulWidget {
  const SecretForm({
    super.key,
    required this.submitLabel,
    required this.onSubmit,
    this.initialKind = SecretKind.pin,
  });

  final String submitLabel;
  final SecretKind initialKind;
  final Future<void> Function(String secret, SecretKind kind) onSubmit;

  @override
  State<SecretForm> createState() => _SecretFormState();
}

class _SecretFormState extends State<SecretForm> {
  final _formKey = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _second = TextEditingController();
  late SecretKind _kind = widget.initialKind;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  bool get _isPin => _kind == SecretKind.pin;

  String? _validate(AppLocalizations l, String? v) {
    final s = v ?? '';
    if (_isPin) {
      if (s.length < minPinLength) return l.pinTooShort(minPinLength);
    } else if (s.characters.length < minPasswordLength) {
      return l.passwordTooShort(minPasswordLength);
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(_first.text, _kind);
    } catch (e) {
      if (mounted) {
        setState(() => _error = describeError(AppLocalizations.of(context), e));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final formatters = _isPin ? [FilteringTextInputFormatter.digitsOnly] : null;
    final keyboard = _isPin
        ? TextInputType.number
        : TextInputType.visiblePassword;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SegmentedButton<SecretKind>(
              // No checkmark: it would change the width when the selection moves.
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: SecretKind.pin,
                  label: Text(l.secretKindPin),
                ),
                ButtonSegment(
                  value: SecretKind.password,
                  label: Text(l.secretKindPassword),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: _busy
                  ? null
                  : (s) => setState(() {
                      _kind = s.single;
                      _first.clear();
                      _second.clear();
                    }),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            key: const Key('secret_first'),
            controller: _first,
            obscureText: true,
            keyboardType: keyboard,
            inputFormatters: formatters,
            decoration: InputDecoration(
              labelText: _isPin ? l.enterPin : l.enterPassword,
            ),
            validator: (v) => _validate(l, v),
          ),
          const SizedBox(height: 8),
          TextFormField(
            key: const Key('secret_second'),
            controller: _second,
            obscureText: true,
            keyboardType: keyboard,
            inputFormatters: formatters,
            decoration: InputDecoration(
              labelText: _isPin ? l.repeatPin : l.repeatPassword,
            ),
            validator: (v) => v == _first.text ? null : l.secretsDontMatch,
            onFieldSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.submitLabel),
          ),
        ],
      ),
    );
  }
}
