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

/// Keeps what the export "saves" instead of opening a dialog.
class CapturedFiles implements BackupFiles {
  CapturedFiles(this.dir);

  final Directory dir;
  String? name;
  Uint8List? bytes;

  @override
  Future<bool> save(String fileName, Uint8List data) async {
    name = fileName;
    bytes = data;
    return true;
  }

  @override
  Future<String?> pick() async => null;

  @override
  Future<String> workDir() async => dir.path;
}

/// Two full fill-ups, an insurance payment and a fitted dashcam →
/// consumption and costs on Reports → CSV export.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('fuel, expenses, cost report and CSV export', (tester) async {
    final dir = Directory.systemTemp.createTempSync('rb_fuel_');
    final files = CapturedFiles(dir);
    addTearDown(() {
      vault_api.vaultLock();
      dir.deleteSync(recursive: true);
    });
    await vault_api.vaultCreate(
      dir: dir.path,
      secret: '135790',
      kind: SecretKind.pin,
    );
    await createVehicle(
      input: const VehicleInput(
        name: 'Octavia',
        distanceUnit: DistanceUnit.km,
        fuelUnit: FuelUnit.litre,
        currencyCode: 'EUR',
      ),
      presetNames: const {},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          vaultDirProvider.overrideWith((ref) => dir.path),
          backupFilesProvider.overrideWithValue(files),
        ],
        child: const RustyBucketApp(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await settle();
    }

    Future<void> fillUp(String odometer, String litres, String cost) async {
      await tap(find.byKey(const Key('add_record')));
      await tap(find.byKey(const Key('add_fuel')));
      await tester.enterText(
        find.byKey(const Key('record_odometer')),
        odometer,
      );
      await tester.enterText(find.byKey(const Key('record_quantity')), litres);
      await tester.enterText(find.byKey(const Key('record_cost')), cost);
      await settle();
      await tap(find.byKey(const Key('record_save')));
    }

    // A fill-up needs an amount.
    await tap(find.byKey(const Key('add_record')));
    await tap(find.byKey(const Key('add_fuel')));
    await tester.enterText(find.byKey(const Key('record_odometer')), '10000');
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Enter the amount filled'), findsOneWidget);
    // The price per litre shows once amount and cost are in.
    await tester.enterText(find.byKey(const Key('record_quantity')), '40');
    await tester.enterText(find.byKey(const Key('record_cost')), '2200');
    await settle();
    expect(find.textContaining('55.00 per l'), findsOneWidget);
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('40 l'), findsOneWidget);

    await fillUp('10500', '35,5', '1952.50');
    expect(find.text('35.5 l'), findsOneWidget);

    // Insurance without an odometer reading; an expense needs an amount.
    await tap(find.byKey(const Key('add_record')));
    await tap(find.byKey(const Key('add_expense')));
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Enter the amount'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('record_cost')), '400');
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Insurance'), findsOneWidget);

    // A fitted dashcam: one-off work, needs a title.
    await tap(find.byKey(const Key('add_record')));
    await tap(find.byKey(const Key('add_repair')));
    await tester.enterText(find.byKey(const Key('record_odometer')), '10500');
    await tap(find.text('Upgrade'));
    await tester.enterText(find.byKey(const Key('record_cost')), '250');
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Say what was done'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('record_title')),
      'Fitted dashcam',
    );
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Fitted dashcam'), findsOneWidget);

    // Reports: 35.5 l over 500 km; costs 2200 + 1952.50 + 400 + 250.
    await tap(find.text('Reports'));
    final average = find.byKey(const Key('fuel_average'));
    await tester.scrollUntilVisible(average, 200);
    expect(
      find.descendant(of: average, matching: find.text('7.1 l/100 km')),
      findsOneWidget,
    );
    expect(find.textContaining('Average over 500 km'), findsOneWidget);
    expect(find.textContaining('75.5 l in 2 fill-ups'), findsOneWidget);
    final year = find.byKey(Key('costs_${DateTime.now().year}'));
    await tester.scrollUntilVisible(year, 200);
    expect(find.text('EUR 4,802.50'), findsWidgets);
    expect(find.textContaining('EUR 960.50 per 100 km'), findsOneWidget);
    await tap(year);
    await tester.scrollUntilVisible(find.text('Insurance'), 200);
    expect(find.text('EUR 400.00'), findsOneWidget);
    expect(find.text('Upgrades'), findsOneWidget);
    expect(find.text('EUR 250.00'), findsOneWidget);

    // Export only fuel records.
    await tap(find.text('Settings'));
    final export = find.byKey(const Key('export_csv'));
    await tester.scrollUntilVisible(
      export,
      200,
      scrollable: find.descendant(
        of: find.byType(SettingsPage),
        matching: find.byType(Scrollable),
      ),
    );
    await tap(export);
    for (final k in [
      'mileage',
      'maintenance',
      'tracking',
      'expense',
      'repair',
    ]) {
      await tap(find.byKey(Key('export_kind_$k')));
    }
    await tap(find.byKey(const Key('export_save')));
    expect(find.text('Exported 2 records'), findsOneWidget);
    expect(files.name, endsWith('.csv'));
    final lines = String.fromCharCodes(files.bytes!)
        .split('\r\n')
        .where((l) => l.isNotEmpty)
        .toList();
    expect(lines, hasLength(3));
    expect(lines[1], endsWith(',fuel,10000,km,2200.00,EUR,,,,40,l,yes,no,,,'));
    expect(
      lines[2],
      endsWith(',fuel,10500,km,1952.50,EUR,,,,35.5,l,yes,no,,,'),
    );
  });
}
