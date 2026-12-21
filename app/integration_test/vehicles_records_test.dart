import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rustybucket/main.dart';
import 'package:rustybucket/src/rust/api/vault.dart' as vault_api;
import 'package:rustybucket/src/rust/frb_generated.dart';
import 'package:rustybucket/src/rust/vault.dart';
import 'package:rustybucket/state/vault_controller.dart';

/// First vehicle → service with spark plugs → mileage → Reports → second
/// vehicle and switching.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('vehicles, records and forecast', (tester) async {
    final dir = Directory.systemTemp.createTempSync('rb_vault_');
    addTearDown(() {
      vault_api.vaultLock();
      dir.deleteSync(recursive: true);
    });
    // Start unlocked: the lock flow has its own test.
    await vault_api.vaultCreate(
      dir: dir.path,
      secret: '135790',
      kind: SecretKind.pin,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultDirProvider.overrideWith((ref) => dir.path)],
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

    // First vehicle.
    await tester.tap(find.byKey(const Key('first_vehicle')));
    await settle();
    await tester.enterText(find.byKey(const Key('vehicle_name')), 'Octavia');
    await tester.tap(find.byKey(const Key('vehicle_save')));
    await settle();
    expect(find.text('Octavia'), findsOneWidget); // app bar
    expect(find.textContaining('No records yet'), findsOneWidget);

    // A service: spark plugs at 50 000, cost 1500.
    await tester.tap(find.byKey(const Key('add_record')));
    await settle();
    await tester.tap(find.byKey(const Key('add_maintenance')));
    await settle();
    await tester.enterText(find.byKey(const Key('record_odometer')), '50000');
    await tester.tap(find.widgetWithText(FilterChip, 'Spark plugs'));
    await tester.enterText(find.byKey(const Key('record_cost')), '1500');
    await tester.tap(find.byKey(const Key('record_save')));
    await settle();
    expect(find.text('Spark plugs'), findsOneWidget);
    expect(find.textContaining('50,000 km'), findsOneWidget);
    expect(find.textContaining('1,500.00'), findsOneWidget);

    // A lower reading on the same day is allowed without asking.
    await tester.tap(find.byKey(const Key('add_record')));
    await settle();
    await tester.tap(find.byKey(const Key('add_mileage')));
    await settle();
    await tester.enterText(find.byKey(const Key('record_odometer')), '50100');
    await tester.tap(find.byKey(const Key('record_save')));
    await settle();
    expect(find.text('Mileage'), findsOneWidget);

    // Reports: spark plugs due at 110 000 km (every 60 000).
    await tester.tap(find.text('Reports'));
    await settle();
    expect(find.text('Spark plugs'), findsOneWidget);
    expect(find.textContaining('at 110,000 km'), findsOneWidget);
    expect(find.textContaining('Add mileage over at least two weeks'), findsOneWidget);
    // Never-done presets ask for their last date.
    expect(find.textContaining('When was it last done?'), findsWidgets);

    // Tracked items: summer and winter tyres from the suggestions.
    await tester.tap(find.text('Settings'));
    await settle();
    await tester.tap(find.byKey(const Key('open_vehicles')));
    await settle();
    await tester.tap(find.byKey(const Key('vehicle_menu_Octavia')));
    await settle();
    await tester.tap(find.text('Tracked items'));
    await settle();
    await tester.tap(find.widgetWithText(ActionChip, 'Summer tyres'));
    await settle();
    await tester.tap(find.widgetWithText(ActionChip, 'Winter tyres'));
    await settle();
    expect(find.text('Winter tyres'), findsOneWidget);
    // Only the roof rack is still suggested.
    expect(find.byType(ActionChip), findsOneWidget);
    await tester.pageBack();
    await settle();
    await tester.pageBack();
    await settle();

    // Winter tyres on at 50 000.
    await tester.tap(find.text('Records'));
    await settle();
    await tester.tap(find.byKey(const Key('add_record')));
    await settle();
    await tester.tap(find.byKey(const Key('add_tracking')));
    await settle();
    await tester.enterText(find.byKey(const Key('record_odometer')), '50000');
    await tester.tap(find.byKey(const Key('record_item')));
    await settle();
    await tester.tap(find.text('Winter tyres').last);
    await settle();
    await tester.tap(find.byKey(const Key('record_save')));
    await settle();
    expect(find.text('Winter tyres installed'), findsOneWidget);

    // Reports: winter tyres on now; summer never on.
    await tester.tap(find.text('Reports'));
    await settle();
    await tester.scrollUntilVisible(find.text('Winter tyres'), 200);
    expect(find.textContaining('On now'), findsOneWidget);

    // A second vehicle appears in the switcher.
    await tester.tap(find.text('Settings'));
    await settle();
    await tester.tap(find.byKey(const Key('open_vehicles')));
    await settle();
    await tester.tap(find.byKey(const Key('add_vehicle')));
    await settle();
    await tester.enterText(find.byKey(const Key('vehicle_name')), 'Van');
    await tester.tap(find.byKey(const Key('vehicle_save')));
    await settle();
    await tester.pageBack();
    await settle();
    await tester.tap(find.text('Records'));
    await settle();
    // The new vehicle is selected and has no records.
    expect(find.textContaining('No records yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('vehicle_switcher')));
    await settle();
    await tester.tap(find.text('Octavia').last);
    await settle();
    expect(find.text('Spark plugs'), findsOneWidget);
  });
}
