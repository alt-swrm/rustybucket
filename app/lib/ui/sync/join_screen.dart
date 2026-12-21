import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../src/rust/api/sync.dart' as sync_api;
import '../errors.dart';
import '../widgets/readable_width.dart';

/// Gets a pairing code: scanned with the camera (Android) or pasted.
/// Pops the code once it parses.
class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _submit(String code) {
    final l = AppLocalizations.of(context);
    try {
      sync_api.syncPairingInfo(code: code);
      Navigator.of(context).pop(code.trim());
    } catch (e) {
      setState(() => _error = describeError(l, e));
    }
  }

  Future<void> _scan() async {
    final code = await Navigator.of(
      context,
    ).push<String>(MaterialPageRoute(builder: (_) => const _ScannerScreen()));
    if (code != null && mounted) _submit(code);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.syncJoinWithCode)),
      body: SafeArea(
        child: ListView(
          padding: readablePadding(context),
          children: [
            if (Platform.isAndroid) ...[
              FilledButton.icon(
                key: const Key('join_scan'),
                onPressed: _scan,
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l.syncScanCode),
              ),
              const SizedBox(height: 32),
            ],
            TextField(
              key: const Key('join_code'),
              controller: _code,
              minLines: 2,
              maxLines: 5,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: l.syncPairingCode,
                hintText: l.syncPasteCodeHint,
                errorText: _error,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                key: const Key('join_submit'),
                onPressed: _code.text.trim().isEmpty
                    ? null
                    : () => _submit(_code.text),
                child: Text(l.syncJoinAction),
              ),
            ),
            const SizedBox(height: 16),
            Text(l.syncPairSteps, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Camera preview that pops the first RustyBucket pairing code it sees.
class _ScannerScreen extends StatefulWidget {
  const _ScannerScreen();

  @override
  State<_ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<_ScannerScreen> {
  final _controller = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
  );
  bool _done = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.syncScanCode)),
      body: MobileScanner(
        controller: _controller,
        onDetect: (capture) {
          if (_done) return;
          for (final b in capture.barcodes) {
            final v = b.rawValue;
            if (v != null && v.startsWith('rbsync1:')) {
              _done = true;
              Navigator.of(context).pop(v);
              return;
            }
          }
        },
        errorBuilder: (context, error) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(l.syncCameraDenied, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}
