// Sync through a real Nextcloud: device A starts a group in Settings → Sync,
// device B joins it from the first-vehicle screen with A's pairing code, and
// a change on B reaches A. Needs the local Nextcloud from RustyCoin's
// `tool/nextcloud.sh start`; pass its address with
// --dart-define=RC_NEXTCLOUD_URL=… (and _USER / _PASSWORD).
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
import 'package:rustybucket/src/rust/error.dart';
import 'package:rustybucket/src/rust/frb_generated.dart';
import 'package:rustybucket/src/rust/vault.dart';
import 'package:rustybucket/state/vault_controller.dart';
import 'package:rustybucket/ui/home_shell.dart';
import 'package:rustybucket/ui/pages/settings_page.dart';
import 'package:rustybucket/ui/sync/sync_screen.dart';
import 'package:rustybucket/ui/vault_gate.dart';

const server = String.fromEnvironment('RC_NEXTCLOUD_URL');
const user = String.fromEnvironment(
  'RC_NEXTCLOUD_USER',
  defaultValue: 'rustycoin',
);
const password = String.fromEnvironment(
  'RC_NEXTCLOUD_PASSWORD',
  defaultValue: 'rustycoin-test-pass',
);

VehicleInput vehicle(String name) => VehicleInput(
  name: name,
  distanceUnit: DistanceUnit.km,
  fuelUnit: FuelUnit.litre,
  currencyCode: 'EUR',
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets(
    'start sync on one device, join it from another',
    skip: server.isEmpty,
    (tester) async {
      final tmp = Directory.systemTemp.createTempSync('rustybucket_sync_');
      addTearDown(() {
        vaultLock();
        tmp.deleteSync(recursive: true);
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

      Future<void> signInManually(String deviceName) async {
        await tester.enterText(find.byKey(const Key('sync_server')), server);
        await tester.enterText(
          find.byKey(const Key('sync_device_name')),
          deviceName,
        );
        await tap(find.byKey(const Key('sync_manual')));
        await tester.enterText(find.byKey(const Key('sync_login')), user);
        await tester.enterText(
          find.byKey(const Key('sync_app_password')),
          password,
        );
        FocusManager.instance.primaryFocus?.unfocus();
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
            .clearSnackBars();
        await tester.pumpAndSettle();
        await tap(find.byKey(const Key('sync_connect_manual')));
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
      await tap(find.byKey(const Key('sync_connect')));
      await signInManually('Phone A');
      await waitFor(find.byKey(const Key('sync_start_new')));
      await tap(find.byKey(const Key('sync_start_new')));
      await waitFor(find.byKey(const Key('sync_now')));
      await waitFor(find.text('Phone A'));
      expect(find.text('This device'), findsOneWidget);

      await tap(find.byKey(const Key('sync_pair')));
      await waitFor(find.byKey(const Key('pairing_code')));
      final code = tester
          .widget<SelectableText>(find.byKey(const Key('pairing_code')))
          .data!;
      expect(code, startsWith('rbsync1:'));
      expect(code, isNot(contains(password)));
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
      expect(find.byKey(const Key('sync_start_new')), findsNothing);
      await tap(find.byKey(const Key('sync_join')));
      await tester.enterText(find.byKey(const Key('join_code')), 'not a code');
      await tester.pumpAndSettle();
      await tap(find.byKey(const Key('join_submit')));
      expect(find.text("That's not a RustyBucket pairing code."), findsOneWidget);
      await tap(find.byKey(const Key('join_code')));
      await tester.enterText(find.byKey(const Key('join_code')), code);
      await tester.pumpAndSettle();
      await tap(find.byKey(const Key('join_submit')));
      // The code carries the server and login; only the password is asked for.
      await waitFor(find.byKey(const Key('sync_server')));
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('sync_server')))
            .controller!
            .text,
        server,
      );
      await signInManually('Laptop B');
      // Back in the app with A's vehicle.
      await waitFor(find.byKey(const Key('add_record')));
      expect(find.text('Octavia'), findsOneWidget);

      // A change on B travels back to A ("Sync now").
      await createVehicle(input: vehicle('Added on B'), presetNames: const {});
      await openSync();
      await tap(find.byKey(const Key('sync_now')));
      await waitFor(find.text('Laptop B'));
      expect(find.textContaining('Last synced'), findsWidgets);

      vaultLock();
      await vaultUnlockWithSecret(dir: dirA.path, secret: '135790');
      final result = await syncNow();
      expect(result.pulled, greaterThan(0));
      expect(
        (await listVehicles()).map((v) => v.name),
        containsAll(['Octavia', 'Added on B']),
      );
      vaultLock();
      await vaultUnlockWithSecret(dir: dirB.path, secret: '246800');

      // B removes A ("lost phone"): the key is rotated without it.
      await tap(find.byKey(const Key('sync_now')));
      await waitFor(find.byTooltip('Remove from sync'));
      await tap(find.byTooltip('Remove from sync'));
      expect(find.text('Remove Phone A?'), findsOneWidget);
      await tap(find.widgetWithText(FilledButton, 'Remove'));
      await waitFor(find.text('Phone A was removed from sync'));
      await waitFor(find.text('Laptop B'));
      expect(find.text('Phone A'), findsNothing);

      // Disconnect: local only, the data stays.
      await tap(find.byKey(const Key('sync_disconnect')));
      await tap(find.widgetWithText(FilledButton, 'Disconnect'));
      await waitFor(find.byKey(const Key('sync_connect')));
      expect((await syncStatus()).connected, isFalse);
      expect((await listVehicles()).map((v) => v.name), contains('Octavia'));
      vaultLock();

      // A learns that it was removed.
      await vaultUnlockWithSecret(dir: dirA.path, secret: '135790');
      await expectLater(
        syncNow(),
        throwsA(isA<CoreError_Sync>().having((e) => e.code, 'code', 'removed')),
      );
      expect((await syncStatus()).lastError, 'removed');
    },
  );
}
