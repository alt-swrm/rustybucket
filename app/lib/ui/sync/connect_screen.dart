import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/device_name.dart';
import '../../src/rust/api/sync.dart' as sync_api;
import '../../src/rust/error.dart';
import '../errors.dart';
import '../widgets/readable_width.dart';

/// Signs in to a Nextcloud: in the browser (Login Flow v2), or with an app
/// password typed in. Pops `true` once connected.
class ConnectScreen extends StatefulWidget {
  const ConnectScreen({super.key, this.serverUrl, this.login});

  /// Prefilled from a pairing code when joining.
  final String? serverUrl;
  final String? login;

  @override
  State<ConnectScreen> createState() => _ConnectScreenState();
}

class _ConnectScreenState extends State<ConnectScreen> {
  late final _server = TextEditingController(text: widget.serverUrl ?? '');
  late final _login = TextEditingController(text: widget.login ?? '');
  final _device = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _waitingForBrowser = false;
  String? _error;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    // Buttons depend on the fields, also when they are filled in by code
    // (prefilled server, device name arriving later).
    for (final c in [_server, _login, _device, _password]) {
      c.addListener(_fieldsChanged);
    }
    defaultDeviceName().then((name) {
      if (mounted && _device.text.isEmpty) _device.text = name;
    });
  }

  @override
  void dispose() {
    _attempt++; // stops polling
    for (final c in [_server, _login, _device, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fieldsChanged() {
    if (mounted) setState(() {});
  }

  bool get _ready =>
      _server.text.trim().isNotEmpty && _device.text.trim().isNotEmpty;

  Future<void> _browserLogin() async {
    final l = AppLocalizations.of(context);
    final attempt = ++_attempt;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final flow = await sync_api.syncLoginStart(
        serverUrl: _server.text,
        deviceName: _device.text.trim(),
      );
      await launchUrl(
        Uri.parse(flow.loginUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      setState(() => _waitingForBrowser = true);
      // The login stays valid for 20 minutes; poll until done or cancelled.
      while (mounted && attempt == _attempt) {
        await Future<void>.delayed(const Duration(seconds: 2));
        if (!mounted || attempt != _attempt) return;
        try {
          final done = await sync_api.syncLoginPoll(
            flow: flow,
            deviceName: _device.text.trim(),
          );
          if (done && mounted) {
            Navigator.of(context).pop(true);
            return;
          }
        } on CoreError_Sync catch (e) {
          // A network blip while polling is not final; anything else is.
          if (e.code == 'offline') continue;
          rethrow;
        }
      }
    } catch (e) {
      if (mounted && attempt == _attempt) {
        setState(() => _error = describeError(l, e));
      }
    } finally {
      if (mounted && attempt == _attempt) {
        setState(() {
          _busy = false;
          _waitingForBrowser = false;
        });
      }
    }
  }

  void _cancelBrowserLogin() {
    _attempt++;
    setState(() {
      _busy = false;
      _waitingForBrowser = false;
    });
  }

  Future<void> _manualLogin() async {
    final l = AppLocalizations.of(context);
    _attempt++;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sync_api.syncConnectManual(
        serverUrl: _server.text,
        login: _login.text,
        appPassword: _password.text,
        deviceName: _device.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.syncConnect)),
      body: SafeArea(
        child: ListView(
          padding: readablePadding(context),
          children: [
            Text(l.syncIntro),
            const SizedBox(height: 24),
            TextField(
              key: const Key('sync_server'),
              controller: _server,
              enabled: !_busy,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: l.syncServerUrl,
                hintText: l.syncServerUrlHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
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
                  onPressed: _cancelBrowserLogin,
                  child: Text(l.cancel),
                ),
              ),
            ] else
              FilledButton.icon(
                key: const Key('sync_browser_login'),
                onPressed: _busy || !_ready ? null : _browserLogin,
                icon: const Icon(Icons.open_in_browser),
                label: Text(l.syncSignInBrowser),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _error!,
                  key: const Key('sync_connect_error'),
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            const SizedBox(height: 16),
            ExpansionTile(
              key: const Key('sync_manual'),
              tilePadding: EdgeInsets.zero,
              title: Text(l.syncUseAppPassword),
              // Room for the first field's floating label.
              childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
              children: [
                TextField(
                  key: const Key('sync_login'),
                  controller: _login,
                  enabled: !_busy,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: l.syncLogin,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  key: const Key('sync_app_password'),
                  controller: _password,
                  enabled: !_busy,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: l.syncAppPassword,
                    helperText: l.syncAppPasswordHint,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    key: const Key('sync_connect_manual'),
                    onPressed:
                        _busy ||
                            !_ready ||
                            _login.text.trim().isEmpty ||
                            _password.text.isEmpty
                        ? null
                        : _manualLogin,
                    child: Text(l.syncConnectAction),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
