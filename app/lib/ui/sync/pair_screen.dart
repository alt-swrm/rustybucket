import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/sync.dart' as sync_api;
import '../errors.dart';
import '../widgets/readable_width.dart';

/// Shows the pairing code as a QR code and as text. The window is
/// already protected from screenshots (FLAG_SECURE).
class PairScreen extends StatefulWidget {
  const PairScreen({super.key});

  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  final Future<String> _code = sync_api.syncPairingCode();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.syncPairDevice)),
      body: SafeArea(
        child: FutureBuilder<String>(
          future: _code,
          builder: (context, snap) {
            if (snap.hasError) {
              return Center(child: Text(describeError(l, snap.error!)));
            }
            final code = snap.data;
            if (code == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              padding: readablePadding(context),
              children: [
                Card(
                  color: theme.colorScheme.errorContainer,
                  child: ListTile(
                    leading: Icon(
                      Icons.warning_amber,
                      color: theme.colorScheme.onErrorContainer,
                    ),
                    title: Text(
                      l.syncPairWarning,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: Container(
                    // Scanners need dark modules on a light background.
                    color: Colors.white,
                    padding: const EdgeInsets.all(16),
                    child: QrImageView(
                      key: const Key('pairing_qr'),
                      data: code,
                      size: 260,
                      backgroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(l.syncPairSteps),
                const SizedBox(height: 16),
                SelectableText(
                  code,
                  key: const Key('pairing_code'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('pairing_copy'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: code));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l.syncCodeCopied)),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy),
                    label: Text(l.syncCopyCode),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
