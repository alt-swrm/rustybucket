import 'dart:io';

import 'package:flutter/services.dart';

import '../src/rust/api/sync.dart' as sync_api;
import '../src/rust/error.dart';

const _channel = MethodChannel('rustybucket/google');

/// Whether Google Drive sync can be offered here: on Android when Google Play
/// services are present (`GoogleAuthChannel.kt`), on desktop when the build
/// has an OAuth client.
Future<bool> googleDriveAvailable() async {
  if (Platform.isAndroid) {
    try {
      return await _channel.invokeMethod<bool>('available') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
  return sync_api.syncGoogleDesktopAvailable();
}

/// An access token for the app's Drive folder from Play Services (Android).
/// Silent unless [interactive]: then Google's account picker and consent may
/// show. Fails with a sync error: `google_sign_in` (Google wants the user),
/// `cancelled`, or `unauthorized`.
Future<String> googleAccessToken({required bool interactive}) async {
  try {
    final token = await _channel.invokeMethod<String>('authorize', {
      'interactive': interactive,
    });
    if (token == null || token.isEmpty) {
      throw const CoreError.sync_(code: 'unauthorized');
    }
    return token;
  } on PlatformException catch (e) {
    throw CoreError.sync_(
      code: switch (e.code) {
        'needs_user' => 'google_sign_in',
        'cancelled' => 'cancelled',
        _ => 'unauthorized',
      },
    );
  }
}

/// Forgets a token Google refused, so the next one is fresh.
Future<void> clearGoogleToken(String token) async {
  try {
    await _channel.invokeMethod<void>('clear', {'token': token});
  } on PlatformException {
    // A stale token that stays cached fails again and is cleared then.
  }
}
