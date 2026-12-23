// Sync through a real RustyLocker: device A connects in Settings → Sync and
// starts a group, its change feed reacts to another device's upload within
// seconds, and device B joins from the first-vehicle screen with A's code.
// Needs a server from rustylocker's `tool/test_server.sh start`; pass it with
// --dart-define=RL_TEST_URL=… (and _USER / _PASSWORD).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rustybucket/main.dart';
import 'package:rustybucket/src/rust/api/sync.dart';
import 'package:rustybucket/src/rust/api/vault.dart';
import 'package:rustybucket/src/rust/api/vehicle.dart';
import 'package:rustybucket/src/rust/domain/vehicle.dart';
import 'package:rustybucket/src/rust/frb_generated.dart';
import 'package:rustybucket/src/rust/vault.dart';
import 'package:rustybucket/state/vault_controller.dart';
import 'package:rustybucket/ui/home_shell.dart';
import 'package:rustybucket/ui/pages/settings_page.dart';
import 'package:rustybucket/ui/sync/sync_screen.dart';
import 'package:rustybucket/ui/vault_gate.dart';

const server = String.fromEnvironment('RL_TEST_URL');
const user = String.fromEnvironment('RL_TEST_USER', defaultValue: 'tester');
const password = String.fromEnvironment(
  'RL_TEST_PASSWORD',
  defaultValue: 'tester-password',
);

VehicleInput vehicle(String name) => VehicleInput(
  name: name,
  distanceUnit: DistanceUnit.km,
  fuelUnit: FuelUnit.litre,
  currencyCode: 'EUR',
);

/// Another app on the same account, talking to the server directly.
class OtherDevice {
  OtherDevice(this.token);

  final String token;
  final _http = HttpClient();

  static Future<OtherDevice> signIn() async {
    final http = HttpClient();
    final req = await http.postUrl(Uri.parse('$server/api/v1/sign-in'));
    req.headers.contentType = ContentType.json;
    req.write(
      jsonEncode({
        'username': user,
        'password': password,
        'device_name': 'locker_sync_test',
      }),
    );
    final resp = await req.close();
    expect(resp.statusCode, 201);
    final body = jsonDecode(await resp.transform(utf8.decoder).join());
    http.close();
    return OtherDevice(body['token'] as String);
  }

  Future<int> send(String method, String path, [List<int>? data]) async {
    final req = await _http.openUrl(method, Uri.parse('$server/api/v1/$path'));
    req.headers.set('Authorization', 'Bearer $token');
    if (data != null) req.add(data);
    final resp = await req.close();
    await resp.drain<void>();
    return resp.statusCode;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets(
    'connect RustyLocker, follow its change feed, join from another device',
    skip: server.isEmpty,
    (tester) async {
      final tmp = Directory.systemTemp.createTempSync('rustybucket_locker_');
      final other = await OtherDevice.signIn();
      addTearDown(() async {
        vaultLock();
        tmp.deleteSync(recursive: true);
        await other.send('DELETE', 'files/RustyBucket');
        await other.send('POST', 'sign-out');
      });
      final dirA = Directory('${tmp.path}/a')..createSync();
      final dirB = Directory('${tmp.path}/b')..createSync();

      Future<void> tap(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      /// Network calls finish outside the test clock; wait for [f] to show up.
      Future<void> waitFor(Finder f, {int seconds = 60}) async {
        for (var i = 0; i < seconds * 4; i++) {
          await tester.pump(const Duration(milliseconds: 250));
          if (f.evaluate().isNotEmpty) return;
        }
        final shown = find
            .byType(Text)
            .evaluate()
            .map((e) => (e.widget as Text).data)
            .whereType<String>()
            .join(' | ');
        fail('timed out waiting for $f; showing: $shown');
      }

      Future<void> openSync() async {
        await tap(find.byIcon(Icons.settings_outlined));
        final item = find.byKey(const Key('open_sync'));
        await tester.scrollUntilVisible(
          item,
          200,
          scrollable: find.descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          ),
        );
        await tap(item);
        await waitFor(find.byType(SyncScreen));
      }

      Future<void> signIn(String deviceName, {bool prefilled = false}) async {
        if (!prefilled) {
          await tester.enterText(
            find.byKey(const Key('locker_server')),
            server,
          );
          await tester.enterText(find.byKey(const Key('locker_login')), user);
        }
        await tester.enterText(
          find.byKey(const Key('locker_device_name')),
          deviceName,
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('locker_password')),
          password,
        );
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
            .clearSnackBars();
        await tester.pumpAndSettle();
        await tap(find.byKey(const Key('locker_connect')));
      }

      // Device A: a vault with a vehicle, opened in the app.
      await vaultCreate(dir: dirA.path, secret: '135790', kind: SecretKind.pin);
      await createVehicle(input: vehicle('Octavia'), presetNames: const {});
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [vaultDirProvider.overrideWith((ref) async => dirA.path)],
          child: const RustyBucketApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(HomeShell), findsOneWidget);

      await openSync();
      await tap(find.byKey(const Key('sync_connect_locker')));
      // A wrong password reads as RustyLocker's, not Nextcloud's.
      await tester.enterText(find.byKey(const Key('locker_server')), server);
      await tester.enterText(find.byKey(const Key('locker_login')), user);
      await tester.enterText(
        find.byKey(const Key('locker_password')),
        'not-the-password',
      );
      await tester.pumpAndSettle();
      await tap(find.byKey(const Key('locker_connect')));
      await waitFor(find.byKey(const Key('locker_connect_error')));
      expect(
        find.textContaining('RustyLocker rejected the login'),
        findsOneWidget,
      );
      await signIn('Phone A', prefilled: true);
      await waitFor(find.byKey(const Key('sync_start_new')));
      await tap(find.byKey(const Key('sync_start_new')));
      await waitFor(find.byKey(const Key('sync_now')));
      await waitFor(find.text('Phone A'));

      // Another device uploads below RustyBucket/: A syncs within seconds,
      // long before its 15-minute timer.
      final before = (await syncStatus()).lastSyncAt!;
      await tester.pump(const Duration(seconds: 2)); // the feed is waiting
      expect(await other.send('PUT', 'dirs/RustyBucket/feed-test'), 204);
      expect(
        await other.send('PUT', 'files/RustyBucket/feed-test/x', [1, 2, 3]),
        204,
      );
      var synced = false;
      for (var i = 0; i < 80 && !synced; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        synced = (await syncStatus()).lastSyncAt! > before;
      }
      expect(synced, isTrue, reason: 'the change feed did not start a sync');

      await tap(find.byKey(const Key('sync_pair')));
      await waitFor(find.byKey(const Key('pairing_code')));
      final code = tester
          .widget<SelectableText>(find.byKey(const Key('pairing_code')))
          .data!;
      expect(code, isNot(contains(password)));
      expect(syncPairingInfo(code: code).backend, 'locker');
      rootNavigatorKey.currentState!.popUntil((r) => r.isFirst);
      await tester.pumpAndSettle();
      vaultLock();

      // Device B: a fresh install joins from the first-vehicle screen.
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [vaultDirProvider.overrideWith((ref) async => dirB.path)],
          child: const RustyBucketApp(),
        ),
      );
      await waitFor(find.byKey(const Key('secret_first')));
      await tester.enterText(find.byKey(const Key('secret_first')), '246800');
      await tester.enterText(find.byKey(const Key('secret_second')), '246800');
      await tap(find.byType(FilledButton));
      await waitFor(find.byKey(const Key('recovery_saved')));
      await tap(find.byKey(const Key('recovery_saved')));
      await tap(find.byType(FilledButton));
      await waitFor(find.byKey(const Key('first_join_sync')));
      await tap(find.byKey(const Key('first_join_sync')));
      await waitFor(find.byKey(const Key('sync_join')));
      await tap(find.byKey(const Key('sync_join')));
      await tester.enterText(find.byKey(const Key('join_code')), code);
      await tester.pumpAndSettle();
      await tap(find.byKey(const Key('join_submit')));
      // The code carries the server and username; only the password is asked for.
      await waitFor(find.byKey(const Key('locker_server')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('locker_server')))
            .controller!
            .text,
        server,
      );
      await signIn('Laptop B', prefilled: true);
      await waitFor(find.byKey(const Key('add_record')));
      expect(find.text('Octavia'), findsOneWidget);

      // A change on B reaches A.
      await createVehicle(input: vehicle('Added on B'), presetNames: const {});
      expect((await syncNow()).pushed, greaterThan(0));
      vaultLock();
      await vaultUnlockWithSecret(dir: dirA.path, secret: '135790');
      expect((await syncNow()).pulled, greaterThan(0));
      expect(
        (await listVehicles()).map((v) => v.name),
        containsAll(['Octavia', 'Added on B']),
      );

      // Disconnecting signs the device out on the server too.
      await syncDisconnect();
      expect((await syncStatus()).connected, isFalse);
    },
  );
}
