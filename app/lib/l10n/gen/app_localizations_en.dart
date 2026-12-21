// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'RustyBucket';

  @override
  String get continueAction => 'Continue';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get recoveryCodeTitle => 'Your recovery code';

  @override
  String get recoveryCodeSubtitle =>
      'If you forget your PIN or password, this code is the only way to get your data back. Write it down and keep it somewhere safe. It won\'t be shown again.';

  @override
  String get recoveryCodeSaved => 'I\'ve written down my recovery code';

  @override
  String get secretKindPin => 'PIN';

  @override
  String get secretKindPassword => 'Password';

  @override
  String pinTooShort(int min) {
    return 'PIN must have at least $min digits';
  }

  @override
  String passwordTooShort(int min) {
    return 'Password must have at least $min characters';
  }

  @override
  String get enterPin => 'PIN';

  @override
  String get enterPassword => 'Password';

  @override
  String get repeatPin => 'Repeat PIN';

  @override
  String get repeatPassword => 'Repeat password';

  @override
  String get secretsDontMatch => 'Entries don\'t match';

  @override
  String get setupTitle => 'Protect your data';

  @override
  String get setupSubtitle =>
      'Everything is stored encrypted on this device. Choose a PIN or password to unlock it.';

  @override
  String get setupCreate => 'Create vault';

  @override
  String get resetSecretTitle => 'Set a new PIN or password';

  @override
  String get resetSecretSubtitle =>
      'You unlocked with your recovery code. Choose a new PIN or password to continue.';

  @override
  String get unlockTitle => 'Unlock RustyBucket';

  @override
  String get biometricPromptSubtitle => 'Confirm with your fingerprint';

  @override
  String get usePinInstead => 'Use PIN or password';

  @override
  String get biometricInvalidated =>
      'Fingerprints changed on this device. Unlock with your PIN or password, then turn fingerprint unlock on again in Settings.';

  @override
  String get biometricLockout => 'Too many attempts. Use your PIN or password.';

  @override
  String get biometricFailed => 'Fingerprint unlock isn\'t available right now';

  @override
  String get enterRecoveryCode => 'Recovery code';

  @override
  String get unlock => 'Unlock';

  @override
  String get useFingerprint => 'Unlock with fingerprint';

  @override
  String get useSecretInstead => 'Use PIN or password instead';

  @override
  String get forgotSecret => 'Forgot PIN or password?';

  @override
  String errUnexpected(String details) {
    return 'Unexpected error: $details';
  }

  @override
  String get errWrongCredentials => 'Wrong PIN, password or recovery code';

  @override
  String errTooManyAttempts(int seconds) {
    return 'Too many attempts. Try again in $seconds s.';
  }

  @override
  String get errWeakSecret => 'PIN or password is too short';

  @override
  String get errVaultLocked => 'The vault is locked';

  @override
  String get errCorrupt => 'Data file is damaged or can\'t be read';

  @override
  String get errSchemaTooNew =>
      'This data was created by a newer version of the app. Please update.';

  @override
  String get errNotFound => 'Item not found. It may have been deleted.';

  @override
  String get invalidEmptyName => 'Enter a name';

  @override
  String get invalidDuplicateName => 'This name is already used';

  @override
  String get autoLock => 'Auto-lock';

  @override
  String get autoLockImmediately => 'Immediately';

  @override
  String autoLockSeconds(int count) {
    return 'After $count s';
  }

  @override
  String autoLockMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'After $count minutes',
      one: 'After 1 minute',
    );
    return '$_temp0';
  }

  @override
  String get changeSecret => 'Change PIN or password';

  @override
  String get aboutAppVersion => 'App version';

  @override
  String get aboutCoreVersion => 'Core version';

  @override
  String get aboutSqlcipherVersion => 'SQLCipher version';

  @override
  String get aboutSchemaVersion => 'Database schema';

  @override
  String get tabReports => 'Reports';

  @override
  String get tabSettings => 'Settings';

  @override
  String get settingsSecurity => 'Security';

  @override
  String get settingsAbout => 'About';

  @override
  String get newRecoveryCode => 'New recovery code';

  @override
  String get newRecoveryCodeHint => 'Your current code stops working';

  @override
  String get newRecoveryCodeConfirm =>
      'A new recovery code will be generated and your current one will stop working.';

  @override
  String get lockNow => 'Lock now';

  @override
  String get unlockWithFingerprint => 'Unlock with fingerprint';

  @override
  String get enableFingerprintTitle => 'Enable fingerprint unlock';

  @override
  String get tabRecords => 'Records';

  @override
  String get invalidOutOfRange => 'Value is out of range';

  @override
  String get recordsEmpty =>
      'No records yet. Vehicles and records arrive in the next update.';

  @override
  String get reportsEmpty =>
      'Upcoming maintenance and tracking totals will appear here.';

  @override
  String get aboutCommit => 'Commit';

  @override
  String get secretChanged => 'PIN or password changed';
}
