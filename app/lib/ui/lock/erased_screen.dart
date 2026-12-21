import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import 'lock_scaffold.dart';

/// Says why the data is gone: another device removed this one from sync and
/// asked it to erase its data. Then the app starts over.
class ErasedScreen extends StatelessWidget {
  const ErasedScreen({super.key, required this.by, required this.onDone});

  /// The name of the device that asked (may be empty).
  final String by;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return LockScaffold(
      title: l.erasedTitle,
      subtitle: by.isEmpty ? l.erasedBodyUnknown : l.erasedBody(by),
      child: FilledButton(
        key: const Key('erased_done'),
        onPressed: onDone,
        child: Text(l.continueAction),
      ),
    );
  }
}
