import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import 'lock_scaffold.dart';

/// Shows a recovery code once and requires the user to confirm they saved it.
/// Deliberately has no copy button: the clipboard is readable by other apps.
class RecoveryCodeScreen extends StatefulWidget {
  const RecoveryCodeScreen({
    super.key,
    required this.code,
    required this.onDone,
  });

  final String code;
  final VoidCallback onDone;

  @override
  State<RecoveryCodeScreen> createState() => _RecoveryCodeScreenState();
}

class _RecoveryCodeScreenState extends State<RecoveryCodeScreen> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return LockScaffold(
      title: l.recoveryCodeTitle,
      subtitle: l.recoveryCodeSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SelectableText(
                widget.code,
                key: const Key('recovery_code'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFamily: 'monospace',
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const Key('recovery_saved'),
            value: _saved,
            onChanged: (v) => setState(() => _saved = v ?? false),
            title: Text(l.recoveryCodeSaved),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _saved ? widget.onDone : null,
            child: Text(l.continueAction),
          ),
        ],
      ),
    );
  }
}
