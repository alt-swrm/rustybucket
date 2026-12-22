import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rustybucket/main.dart';
import 'package:rustybucket/src/rust/api/record.dart';
import 'package:rustybucket/src/rust/api/vault.dart' as vault_api;
import 'package:rustybucket/src/rust/api/vehicle.dart';
import 'package:rustybucket/src/rust/domain/record.dart';
import 'package:rustybucket/src/rust/domain/vehicle.dart';
import 'package:rustybucket/src/rust/frb_generated.dart';
import 'package:rustybucket/src/rust/vault.dart';
import 'package:rustybucket/state/vault_controller.dart';

/// Records without an odometer reading: the list and the editor show the
/// reading estimated for their date, between the readings around it.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('odometer left empty is estimated for its date', (tester) async {
    final dir = Directory.systemTemp.createTempSync('rb_estimate_');
    addTearDown(() {
      vault_api.vaultLock();
      dir.deleteSync(recursive: true);
    });
    await vault_api.vaultCreate(
      dir: dir.path,
      secret: '135790',
      kind: SecretKind.pin,
    );
    final v = await createVehicle(
      input: const VehicleInput(
        name: 'Passat',
        distanceUnit: DistanceUnit.km,
        fuelUnit: FuelUnit.litre,
        currencyCode: 'UAH',
      ),
      presetNames: const {},
    );
    RecordInput input(
      String date,
      int? odometer, {
      RecordKind kind = RecordKind.mileage,
      RepairDetails? repair,
    }) => RecordInput(
      vehicleId: v.id,
      kind: kind,
      date: date,
      odometer: odometer,
      notes: '',
      typeIds: const [],
      repair: repair,
    );
    await createRecord(input: input('2022-10-02', 42070));
    await createRecord(input: input('2023-08-11', 49833));
    await createRecord(
      input: input(
        '2023-07-07',
        null,
        kind: RecordKind.repair,
        repair: const RepairDetails(
          title: 'Painted rear bumper',
          work: RepairWork.repair,
        ),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultDirProvider.overrideWith((ref) => dir.path)],
        child: const RustyBucketApp(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(Finder f) async {
      await tester.tap(f);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    // 278 of 313 days from 42 070 to 49 833.
    expect(find.textContaining('≈ 48,965 km'), findsOneWidget);

    // The editor leaves the field empty and hints the estimate for the date.
    await tap(find.text('Painted rear bumper'));
    final field = find.byKey(const Key('record_odometer'));
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: field, matching: find.byType(TextField)),
          )
          .controller!
          .text,
      isEmpty,
    );
    expect(find.text('≈ 48,965'), findsOneWidget);
    expect(find.textContaining('the estimate is used'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // A mileage record still needs a reading.
    await tap(find.byKey(const Key('add_record')));
    await tap(find.byKey(const Key('add_mileage')));
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Enter the odometer reading'), findsOneWidget);
    // A repair today can go without one.
    await tap(find.byKey(const Key('kind_repair')));
    await tester.enterText(
      find.byKey(const Key('record_title')),
      'Fitted dashcam',
    );
    await tap(find.byKey(const Key('record_save')));
    expect(find.text('Fitted dashcam'), findsOneWidget);
    final saved = (await listRecords(vehicleId: v.id)).first;
    expect(saved.odometer, isNull);
    expect(saved.estimatedOdometer, greaterThanOrEqualTo(49833));
  });
}
