import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../state/vault_controller.dart';
import 'lock_scaffold.dart';
import 'secret_form.dart';

/// First run: choose a PIN or password, which creates the encrypted vault.
class SetupScreen extends ConsumerWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return LockScaffold(
      title: l.setupTitle,
      subtitle: l.setupSubtitle,
      child: SecretForm(
        submitLabel: l.setupCreate,
        onSubmit: ref.read(vaultProvider.notifier).create,
      ),
    );
  }
}

/// After a recovery-code unlock: the old PIN/password is presumed lost.
class ResetSecretScreen extends ConsumerWidget {
  const ResetSecretScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return LockScaffold(
      title: l.resetSecretTitle,
      subtitle: l.resetSecretSubtitle,
      child: SecretForm(
        submitLabel: l.save,
        onSubmit: ref.read(vaultProvider.notifier).resetSecret,
      ),
    );
  }
}
