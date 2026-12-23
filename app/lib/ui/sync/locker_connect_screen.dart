import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../../platform/device_name.dart';
import '../../src/rust/api/sync.dart' as sync_api;
import '../errors.dart';
import '../widgets/readable_width.dart';

/// Signs in to a RustyLocker with username and password; the core keeps only
/// the device token the server hands out. Pops `true` once connected.
class LockerConnectScreen extends StatefulWidget {
  const LockerConnectScreen({super.key, this.serverUrl, this.login});

  /// Prefilled from a pairing code when joining.
  final String? serverUrl;
  final String? login;

  @override
  State<LockerConnectScreen> createState() => _LockerConnectScreenState();
}

class _LockerConnectScreenState extends State<LockerConnectScreen> {
  late final _server = TextEditingController(text: widget.serverUrl ?? '');
  late final _login = TextEditingController(text: widget.login ?? '');
  final _password = TextEditingController();
  final _device = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in [_server, _login, _password, _device]) {
      c.addListener(_fieldsChanged);
    }
    defaultDeviceName().then((name) {
      if (mounted && _device.text.isEmpty) _device.text = name;
    });
  }

  @override
  void dispose() {
    for (final c in [_server, _login, _password, _device]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fieldsChanged() {
    if (mounted) setState(() {});
  }

  bool get _ready =>
      _server.text.trim().isNotEmpty &&
      _login.text.trim().isNotEmpty &&
      _password.text.isNotEmpty &&
      _device.text.trim().isNotEmpty;

  Future<void> _connect() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await sync_api.syncLockerConnect(
        serverUrl: _server.text,
        username: _login.text,
        password: _password.text,
        deviceName: _device.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = describeError(l, e, locker: true));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    InputDecoration field(String label, {String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
    );
    return Scaffold(
      appBar: AppBar(title: Text(l.syncConnectLocker)),
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: readablePadding(context),
            children: [
              Text(l.syncLockerIntro),
              const SizedBox(height: 24),
              TextField(
                key: const Key('locker_server'),
                controller: _server,
                enabled: !_busy,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: field(
                  l.syncServerUrl,
                  hint: l.syncLockerServerHint,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('locker_login'),
                controller: _login,
                enabled: !_busy,
                autocorrect: false,
                autofillHints: const [AutofillHints.username],
                decoration: field(l.syncLogin),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('locker_password'),
                controller: _password,
                enabled: !_busy,
                obscureText: true,
                autocorrect: false,
                enableSuggestions: false,
                autofillHints: const [AutofillHints.password],
                decoration: field(l.syncPassword),
                onSubmitted: (_) => _ready && !_busy ? _connect() : null,
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('locker_device_name'),
                controller: _device,
                enabled: !_busy,
                decoration: field(l.syncDeviceName),
              ),
              const SizedBox(height: 24),
              FilledButton(
                key: const Key('locker_connect'),
                onPressed: _busy || !_ready ? null : _connect,
                child: _busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l.syncConnectAction),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    key: const Key('locker_connect_error'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
