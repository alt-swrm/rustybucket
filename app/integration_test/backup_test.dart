import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rustybucket/main.dart';
import 'package:rustybucket/platform/files.dart';
import 'package:rustybucket/src/rust/api/vault.dart' as vault_api;
import 'package:rustybucket/src/rust/api/vehicle.dart';
import 'package:rustybucket/src/rust/domain/vehicle.dart';
import 'package:rustybucket/src/rust/frb_generated.dart';
import 'package:rustybucket/src/rust/vault.dart';
import 'package:rustybucket/state/vault_controller.dart';
import 'package:rustybucket/ui/pages/settings_page.dart';

/// Stands in for the native save/open dialogs: saves into a temp directory
/// and "picks" the most recently saved file.
class TestBackupFiles implements BackupFiles {
  TestBackupFiles(this.dir);

  final Directory dir;
  String? pickPath;

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    final path = '${dir.path}/$fileName';
    await File(path).writeAsBytes(bytes);
    pickPath = path;
    return true;
  }

  @override
  Future<String?> pick() async => pickPath;

  @override
  Future<String> workDir() async => dir.path;
}

VehicleInput vehicle(String name) => VehicleInput(
  name: name,
  distanceUnit: DistanceUnit.km,
  fuelUnit: FuelUnit.litre,
  currencyCode: 'EUR',
);

/// Settings → Create backup → a vehicle is deleted → Restore (merge) brings
/// it back.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('create a backup and restore it', (tester) async {
    final tmp = Directory.systemTemp.createTempSync('rb_backup_');
    final vaultDir = Directory('${tmp.path}/vault')..createSync();
    final files = TestBackupFiles(Directory('${tmp.path}/files')..createSync());
    addTearDown(() {
      vault_api.vaultLock();
      tmp.deleteSync(recursive: true);
    });
    await vault_api.vaultCreate(
      dir: vaultDir.path,
      secret: '135790',
      kind: SecretKind.pin,
    );
    await createVehicle(input: vehicle('Octavia'), presetNames: const {});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vaultDirProvider.overrideWith((ref) => vaultDir.path),
          backupFilesProvider.overrideWithValue(files),
        ],
        child: const RustyBucketApp(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    /// Argon2 and file I/O finish outside the test clock.
    Future<void> waitFor(Finder f) async {
      for (var i = 0; i < 240; i++) {
        await tester.pump(const Duration(milliseconds: 250));
        if (f.evaluate().isNotEmpty) return;
      }
      fail('timed out waiting for $f');
    }

    Future<void> openSetting(String key) async {
      final item = find.byKey(Key(key));
      await tester.scrollUntilVisible(
        item,
        200,
        scrollable: find.descendant(
          of: find.byType(SettingsPage),
          matching: find.byType(Scrollable),
        ),
      );
      await tap(item);
    }

    await tap(find.byIcon(Icons.settings_outlined));

    // Create: the password is asked twice and must be long enough.
    await openSetting('create_backup');
    await tester.enterText(find.byKey(const Key('backup_password')), 'short');
    await tester.enterText(
      find.byKey(const Key('backup_password_repeat')),
      'short',
    );
    await tap(find.byKey(const Key('backup_password_ok')));
    expect(find.textContaining('at least 8'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('backup_password')),
      'backup-pass',
    );
    await tester.enterText(
      find.byKey(const Key('backup_password_repeat')),
      'backup-pass',
    );
    await tap(find.byKey(const Key('backup_password_ok')));
    await waitFor(find.text('Backup saved'));
    expect(files.pickPath, endsWith('.rbbak'));
    expect(files.pickPath, contains('rustybucket-'));

    // The vehicle goes; the backup brings it back.
    final id = (await listVehicles()).single.id;
    await deleteVehicle(id: id);
    expect(await listVehicles(), isEmpty);

    await openSetting('restore_backup');
    await tester.enterText(
      find.byKey(const Key('backup_password')),
      'wrong-password',
    );
    await tap(find.byKey(const Key('backup_password_ok')));
    await waitFor(find.text('Wrong backup password'));
    await tester.enterText(
      find.byKey(const Key('backup_password')),
      'backup-pass',
    );
    await tap(find.byKey(const Key('backup_password_ok')));
    await waitFor(find.byKey(const Key('restore_merge')));
    expect(find.textContaining('Vehicles: 1'), findsOneWidget);
    await tap(find.byKey(const Key('restore_merge')));
    await waitFor(find.textContaining('Restored.'));
    // Merge: the newer deletion wins over the backup's older copy.
    expect(await listVehicles(), isEmpty);

    // Replace takes the backup as it is.
    await openSetting('restore_backup');
    await tester.enterText(
      find.byKey(const Key('backup_password')),
      'backup-pass',
    );
    await tap(find.byKey(const Key('backup_password_ok')));
    await waitFor(find.byKey(const Key('restore_replace')));
    await tap(find.byKey(const Key('restore_replace')));
    await tap(find.widgetWithText(FilledButton, 'Replace'));
    await waitFor(find.textContaining('Restored.'));
    expect((await listVehicles()).map((v) => v.name), ['Octavia']);
  });
}
