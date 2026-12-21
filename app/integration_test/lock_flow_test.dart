import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rustybucket/main.dart';
import 'package:rustybucket/src/rust/frb_generated.dart';
import 'package:rustybucket/state/vault_controller.dart';

/// Create vault → recovery code → home → lock → wrong PIN → unlock →
/// lock → unlock with the recovery code → set a new PIN.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => RustLib.init());

  testWidgets('lock flow', (tester) async {
    final dir = Directory.systemTemp.createTempSync('rb_vault_');
    addTearDown(() => dir.deleteSync(recursive: true));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vaultDirProvider.overrideWith((ref) => dir.path)],
        child: const RustyBucketApp(),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> settle() async {
      // Argon2 runs on a Rust thread; give it real time.
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    // Setup.
    await tester.enterText(find.byKey(const Key('secret_first')), '135790');
    await tester.enterText(find.byKey(const Key('secret_second')), '135790');
    await tester.tap(find.byType(FilledButton));
    await settle();

    // Recovery code shown once.
    final code = tester
        .widget<SelectableText>(find.byKey(const Key('recovery_code')))
        .data!;
    expect(code.length, 29);
    await tester.tap(find.byKey(const Key('recovery_saved')));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await settle();
    expect(find.byKey(const Key('lock_now')), findsOneWidget);

    // Lock, wrong PIN, right PIN.
    await tester.tap(find.byKey(const Key('lock_now')));
    await settle();
    await tester.enterText(find.byKey(const Key('unlock_input')), '000000');
    await tester.tap(find.byKey(const Key('unlock_button')));
    await settle();
    expect(find.text('Wrong PIN, password or recovery code'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('unlock_input')), '135790');
    await tester.tap(find.byKey(const Key('unlock_button')));
    await settle();
    expect(find.byKey(const Key('lock_now')), findsOneWidget);

    // Recovery code unlock forces a new PIN.
    await tester.tap(find.byKey(const Key('lock_now')));
    await settle();
    await tester.tap(find.text('Forgot PIN or password?'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('unlock_input')), code);
    await tester.tap(find.byKey(const Key('unlock_button')));
    await settle();
    await tester.enterText(find.byKey(const Key('secret_first')), '246802');
    await tester.enterText(find.byKey(const Key('secret_second')), '246802');
    await tester.tap(find.byType(FilledButton));
    await settle();
    expect(find.byKey(const Key('lock_now')), findsOneWidget);
  });
}
