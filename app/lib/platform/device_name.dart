import 'dart:io';

import 'package:flutter/services.dart';

const _channel = MethodChannel('rustybucket/device');

/// A default name for this device in the sync group: the phone model on
/// Android, the host name elsewhere. The user can change it.
Future<String> defaultDeviceName() async {
  if (Platform.isAndroid) {
    try {
      final name = await _channel.invokeMethod<String>('name');
      if (name != null && name.trim().isNotEmpty) return name.trim();
    } on PlatformException {
      // fall through
    } on MissingPluginException {
      // fall through
    }
    return 'Android';
  }
  final host = Platform.localHostname.trim();
  return host.isEmpty ? Platform.operatingSystem : host;
}
