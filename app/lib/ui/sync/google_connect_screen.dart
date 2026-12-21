import 'dart:io';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/device_name.dart';
import '../../platform/google_auth.dart';
import '../../src/rust/api/sync.dart' as sync_api;
import '../../src/rust/error.dart';
import '../errors.dart';
import '../widgets/readable_width.dart';

/// Connects Google Drive: Google's account picker on Android, the
/// browser on desktop. Pops `true` once connected.
class GoogleConnectScreen extends StatefulWidget {
  const GoogleConnectScreen({super.key, this.loginHint});

  /// The account a pairing code names, preselected when joining.
  final String? loginHint;

  @override
  State<GoogleConnectScreen> createState() => _GoogleConnectScreenState();
}

class _GoogleConnectScreenState extends State<GoogleConnectScreen> {
  final _device = TextEditingController();
  bool _busy = false;
  bool _waitingForBrowser = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _device.addListener(() {
      if (mounted) setState(() {});
    });
    defaultDeviceName().then((name) {
      if (mounted && _device.text.isEmpty) _device.text = name;
    });
  }

  @override
  void dispose() {
    if (_waitingForBrowser) sync_api.syncGoogleLoginCancel();
    _device.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final device = _device.text.trim();
    try {
      if (Platform.isAndroid) {
        final token = await googleAccessToken(interactive: true);
        await sync_api.syncGoogleConnectToken(
          accessToken: token,
          deviceName: device,
        );
      } else {
        final url = await sync_api.syncGoogleLoginStart(
          loginHint: widget.loginHint,
        );
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        if (!mounted) return;
        setState(() => _waitingForBrowser = true);
        await sync_api.syncGoogleLoginFinish(
          deviceName: device,
          doneText: l.syncGoogleBrowserDone,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on CoreError_Sync catch (e) {
      // Backing out of Google's screen or Cancel here is not an error.
      if (mounted && e.code != 'cancelled') {
        setState(() => _error = describeError(l, e, google: true));
      }
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e, google: true));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _waitingForBrowser = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.syncConnectGoogle)),
      body: SafeArea(
        child: ListView(
          padding: readablePadding(context),
          children: [
            Text(l.syncGoogleIntro),
            const SizedBox(height: 24),
            TextField(
              key: const Key('sync_device_name'),
              controller: _device,
              enabled: !_busy,
              decoration: InputDecoration(
                labelText: l.syncDeviceName,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            if (_waitingForBrowser) ...[
              Row(
                children: [
                  const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  const SizedBox(width: 16),
                  Expanded(child: Text(l.syncWaitingForBrowser)),
                ],
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const Key('google_cancel'),
                  onPressed: sync_api.syncGoogleLoginCancel,
                  child: Text(l.cancel),
                ),
              ),
            ] else
              FilledButton.icon(
                key: const Key('google_sign_in'),
                onPressed: _busy || _device.text.trim().isEmpty
                    ? null
                    : _signIn,
                icon: const Icon(Icons.login),
                label: Text(l.syncSignInGoogle),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _error!,
                  key: const Key('google_connect_error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
