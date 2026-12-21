import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_uk.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('uk'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'RustyBucket'**
  String get appTitle;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @recoveryCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Your recovery code'**
  String get recoveryCodeTitle;

  /// No description provided for @recoveryCodeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'If you forget your PIN or password, this code is the only way to get your data back. Write it down and keep it somewhere safe. It won\'t be shown again.'**
  String get recoveryCodeSubtitle;

  /// No description provided for @recoveryCodeSaved.
  ///
  /// In en, this message translates to:
  /// **'I\'ve written down my recovery code'**
  String get recoveryCodeSaved;

  /// No description provided for @secretKindPin.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get secretKindPin;

  /// No description provided for @secretKindPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get secretKindPassword;

  /// No description provided for @pinTooShort.
  ///
  /// In en, this message translates to:
  /// **'PIN must have at least {min} digits'**
  String pinTooShort(int min);

  /// No description provided for @passwordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Password must have at least {min} characters'**
  String passwordTooShort(int min);

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get enterPin;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get enterPassword;

  /// No description provided for @repeatPin.
  ///
  /// In en, this message translates to:
  /// **'Repeat PIN'**
  String get repeatPin;

  /// No description provided for @repeatPassword.
  ///
  /// In en, this message translates to:
  /// **'Repeat password'**
  String get repeatPassword;

  /// No description provided for @secretsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'Entries don\'t match'**
  String get secretsDontMatch;

  /// No description provided for @setupTitle.
  ///
  /// In en, this message translates to:
  /// **'Protect your data'**
  String get setupTitle;

  /// No description provided for @setupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Everything is stored encrypted on this device. Choose a PIN or password to unlock it.'**
  String get setupSubtitle;

  /// No description provided for @setupCreate.
  ///
  /// In en, this message translates to:
  /// **'Create vault'**
  String get setupCreate;

  /// No description provided for @resetSecretTitle.
  ///
  /// In en, this message translates to:
  /// **'Set a new PIN or password'**
  String get resetSecretTitle;

  /// No description provided for @resetSecretSubtitle.
  ///
  /// In en, this message translates to:
  /// **'You unlocked with your recovery code. Choose a new PIN or password to continue.'**
  String get resetSecretSubtitle;

  /// No description provided for @unlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock RustyBucket'**
  String get unlockTitle;

  /// No description provided for @biometricPromptSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm with your fingerprint'**
  String get biometricPromptSubtitle;

  /// No description provided for @usePinInstead.
  ///
  /// In en, this message translates to:
  /// **'Use PIN or password'**
  String get usePinInstead;

  /// No description provided for @biometricInvalidated.
  ///
  /// In en, this message translates to:
  /// **'Fingerprints changed on this device. Unlock with your PIN or password, then turn fingerprint unlock on again in Settings.'**
  String get biometricInvalidated;

  /// No description provided for @biometricLockout.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Use your PIN or password.'**
  String get biometricLockout;

  /// No description provided for @biometricFailed.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint unlock isn\'t available right now'**
  String get biometricFailed;

  /// No description provided for @enterRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Recovery code'**
  String get enterRecoveryCode;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @useFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint'**
  String get useFingerprint;

  /// No description provided for @useSecretInstead.
  ///
  /// In en, this message translates to:
  /// **'Use PIN or password instead'**
  String get useSecretInstead;

  /// No description provided for @forgotSecret.
  ///
  /// In en, this message translates to:
  /// **'Forgot PIN or password?'**
  String get forgotSecret;

  /// No description provided for @errUnexpected.
  ///
  /// In en, this message translates to:
  /// **'Unexpected error: {details}'**
  String errUnexpected(String details);

  /// No description provided for @errWrongCredentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN, password or recovery code'**
  String get errWrongCredentials;

  /// No description provided for @errTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in {seconds} s.'**
  String errTooManyAttempts(int seconds);

  /// No description provided for @errWeakSecret.
  ///
  /// In en, this message translates to:
  /// **'PIN or password is too short'**
  String get errWeakSecret;

  /// No description provided for @errVaultLocked.
  ///
  /// In en, this message translates to:
  /// **'The vault is locked'**
  String get errVaultLocked;

  /// No description provided for @errCorrupt.
  ///
  /// In en, this message translates to:
  /// **'Data file is damaged or can\'t be read'**
  String get errCorrupt;

  /// No description provided for @errSchemaTooNew.
  ///
  /// In en, this message translates to:
  /// **'This data was created by a newer version of the app. Please update.'**
  String get errSchemaTooNew;

  /// No description provided for @errNotFound.
  ///
  /// In en, this message translates to:
  /// **'Item not found. It may have been deleted.'**
  String get errNotFound;

  /// No description provided for @invalidEmptyName.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get invalidEmptyName;

  /// No description provided for @invalidDuplicateName.
  ///
  /// In en, this message translates to:
  /// **'This name is already used'**
  String get invalidDuplicateName;

  /// No description provided for @autoLock.
  ///
  /// In en, this message translates to:
  /// **'Auto-lock'**
  String get autoLock;

  /// No description provided for @autoLockImmediately.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get autoLockImmediately;

  /// No description provided for @autoLockSeconds.
  ///
  /// In en, this message translates to:
  /// **'After {count} s'**
  String autoLockSeconds(int count);

  /// No description provided for @autoLockMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{After 1 minute} other{After {count} minutes}}'**
  String autoLockMinutes(int count);

  /// No description provided for @changeSecret.
  ///
  /// In en, this message translates to:
  /// **'Change PIN or password'**
  String get changeSecret;

  /// No description provided for @aboutAppVersion.
  ///
  /// In en, this message translates to:
  /// **'App version'**
  String get aboutAppVersion;

  /// No description provided for @aboutCoreVersion.
  ///
  /// In en, this message translates to:
  /// **'Core version'**
  String get aboutCoreVersion;

  /// No description provided for @aboutSqlcipherVersion.
  ///
  /// In en, this message translates to:
  /// **'SQLCipher version'**
  String get aboutSqlcipherVersion;

  /// No description provided for @aboutSchemaVersion.
  ///
  /// In en, this message translates to:
  /// **'Database schema'**
  String get aboutSchemaVersion;

  /// No description provided for @tabReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get tabReports;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @settingsSecurity.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get settingsSecurity;

  /// No description provided for @settingsAbout.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAbout;

  /// No description provided for @newRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'New recovery code'**
  String get newRecoveryCode;

  /// No description provided for @newRecoveryCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Your current code stops working'**
  String get newRecoveryCodeHint;

  /// No description provided for @newRecoveryCodeConfirm.
  ///
  /// In en, this message translates to:
  /// **'A new recovery code will be generated and your current one will stop working.'**
  String get newRecoveryCodeConfirm;

  /// No description provided for @lockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock now'**
  String get lockNow;

  /// No description provided for @unlockWithFingerprint.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint'**
  String get unlockWithFingerprint;

  /// No description provided for @enableFingerprintTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable fingerprint unlock'**
  String get enableFingerprintTitle;

  /// No description provided for @tabRecords.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get tabRecords;

  /// No description provided for @invalidOutOfRange.
  ///
  /// In en, this message translates to:
  /// **'Value is out of range'**
  String get invalidOutOfRange;

  /// No description provided for @recordsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No records yet. Vehicles and records arrive in the next update.'**
  String get recordsEmpty;

  /// No description provided for @reportsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Upcoming maintenance and tracking totals will appear here.'**
  String get reportsEmpty;

  /// No description provided for @aboutCommit.
  ///
  /// In en, this message translates to:
  /// **'Commit'**
  String get aboutCommit;

  /// No description provided for @secretChanged.
  ///
  /// In en, this message translates to:
  /// **'PIN or password changed'**
  String get secretChanged;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'uk'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'uk':
      return AppLocalizationsUk();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
