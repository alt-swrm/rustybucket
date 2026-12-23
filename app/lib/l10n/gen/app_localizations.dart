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

  /// No description provided for @presetEngineOil.
  ///
  /// In en, this message translates to:
  /// **'Engine oil & filter'**
  String get presetEngineOil;

  /// No description provided for @presetAirFilter.
  ///
  /// In en, this message translates to:
  /// **'Air filter'**
  String get presetAirFilter;

  /// No description provided for @presetCabinFilter.
  ///
  /// In en, this message translates to:
  /// **'Cabin filter'**
  String get presetCabinFilter;

  /// No description provided for @presetFuelFilter.
  ///
  /// In en, this message translates to:
  /// **'Fuel filter'**
  String get presetFuelFilter;

  /// No description provided for @presetSparkPlugs.
  ///
  /// In en, this message translates to:
  /// **'Spark plugs'**
  String get presetSparkPlugs;

  /// No description provided for @presetBrakeFluid.
  ///
  /// In en, this message translates to:
  /// **'Brake fluid'**
  String get presetBrakeFluid;

  /// No description provided for @presetBrakePads.
  ///
  /// In en, this message translates to:
  /// **'Brake pads'**
  String get presetBrakePads;

  /// No description provided for @presetCoolant.
  ///
  /// In en, this message translates to:
  /// **'Coolant'**
  String get presetCoolant;

  /// No description provided for @presetTransmissionFluid.
  ///
  /// In en, this message translates to:
  /// **'Transmission fluid'**
  String get presetTransmissionFluid;

  /// No description provided for @presetTimingBelt.
  ///
  /// In en, this message translates to:
  /// **'Timing belt'**
  String get presetTimingBelt;

  /// No description provided for @vehicles.
  ///
  /// In en, this message translates to:
  /// **'Vehicles'**
  String get vehicles;

  /// No description provided for @addVehicle.
  ///
  /// In en, this message translates to:
  /// **'Add vehicle'**
  String get addVehicle;

  /// No description provided for @editVehicle.
  ///
  /// In en, this message translates to:
  /// **'Edit vehicle'**
  String get editVehicle;

  /// No description provided for @firstVehicleTitle.
  ///
  /// In en, this message translates to:
  /// **'Add your first vehicle'**
  String get firstVehicleTitle;

  /// No description provided for @firstVehicleBody.
  ///
  /// In en, this message translates to:
  /// **'Records, maintenance and reports are kept per vehicle.'**
  String get firstVehicleBody;

  /// No description provided for @vehicleName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get vehicleName;

  /// No description provided for @vehicleNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Family car'**
  String get vehicleNameHint;

  /// No description provided for @vehicleMake.
  ///
  /// In en, this message translates to:
  /// **'Make'**
  String get vehicleMake;

  /// No description provided for @vehicleModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get vehicleModel;

  /// No description provided for @vehicleYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get vehicleYear;

  /// No description provided for @vehiclePlate.
  ///
  /// In en, this message translates to:
  /// **'Licence plate'**
  String get vehiclePlate;

  /// No description provided for @vehicleVin.
  ///
  /// In en, this message translates to:
  /// **'VIN'**
  String get vehicleVin;

  /// No description provided for @distanceUnit.
  ///
  /// In en, this message translates to:
  /// **'Distance unit'**
  String get distanceUnit;

  /// No description provided for @unitKm.
  ///
  /// In en, this message translates to:
  /// **'km'**
  String get unitKm;

  /// No description provided for @unitMi.
  ///
  /// In en, this message translates to:
  /// **'mi'**
  String get unitMi;

  /// No description provided for @distanceUnitFixed.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be changed later'**
  String get distanceUnitFixed;

  /// No description provided for @currency.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currency;

  /// No description provided for @currencyHint.
  ///
  /// In en, this message translates to:
  /// **'Three letters, e.g. EUR'**
  String get currencyHint;

  /// No description provided for @presetTypesTitle.
  ///
  /// In en, this message translates to:
  /// **'Maintenance to track'**
  String get presetTypesTitle;

  /// No description provided for @presetTypesHint.
  ///
  /// In en, this message translates to:
  /// **'Intervals can be adjusted later in Maintenance types.'**
  String get presetTypesHint;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Restore from archive'**
  String get unarchive;

  /// No description provided for @archived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get archived;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteNamed.
  ///
  /// In en, this message translates to:
  /// **'Delete {name}?'**
  String deleteNamed(String name);

  /// No description provided for @deleteVehicleBody.
  ///
  /// In en, this message translates to:
  /// **'All its records and maintenance types will be deleted.'**
  String get deleteVehicleBody;

  /// No description provided for @maintenanceTypes.
  ///
  /// In en, this message translates to:
  /// **'Maintenance types'**
  String get maintenanceTypes;

  /// No description provided for @addMaintenanceType.
  ///
  /// In en, this message translates to:
  /// **'Add maintenance type'**
  String get addMaintenanceType;

  /// No description provided for @editMaintenanceType.
  ///
  /// In en, this message translates to:
  /// **'Edit maintenance type'**
  String get editMaintenanceType;

  /// No description provided for @intervalDistance.
  ///
  /// In en, this message translates to:
  /// **'Every ({unit})'**
  String intervalDistance(String unit);

  /// No description provided for @intervalMonths.
  ///
  /// In en, this message translates to:
  /// **'Every (months)'**
  String get intervalMonths;

  /// No description provided for @intervalHint.
  ///
  /// In en, this message translates to:
  /// **'Fill in one or both: whichever comes first'**
  String get intervalHint;

  /// No description provided for @lastDoneBeforeApp.
  ///
  /// In en, this message translates to:
  /// **'Last done before the app'**
  String get lastDoneBeforeApp;

  /// No description provided for @lastDoneBeforeAppHint.
  ///
  /// In en, this message translates to:
  /// **'If it was done before your first record here'**
  String get lastDoneBeforeAppHint;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @odometerUnit.
  ///
  /// In en, this message translates to:
  /// **'Odometer ({unit})'**
  String odometerUnit(String unit);

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @everyDistance.
  ///
  /// In en, this message translates to:
  /// **'every {distance} {unit}'**
  String everyDistance(String distance, String unit);

  /// No description provided for @everyMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{every month} other{every {count} months}}'**
  String everyMonths(int count);

  /// No description provided for @orSeparator.
  ///
  /// In en, this message translates to:
  /// **' or '**
  String get orSeparator;

  /// No description provided for @addMileage.
  ///
  /// In en, this message translates to:
  /// **'Add mileage'**
  String get addMileage;

  /// No description provided for @addMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Add maintenance'**
  String get addMaintenance;

  /// No description provided for @editRecord.
  ///
  /// In en, this message translates to:
  /// **'Edit record'**
  String get editRecord;

  /// No description provided for @recordKindMileage.
  ///
  /// In en, this message translates to:
  /// **'Mileage'**
  String get recordKindMileage;

  /// No description provided for @recordKindMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get recordKindMaintenance;

  /// No description provided for @odometerRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the odometer reading'**
  String get odometerRequired;

  /// No description provided for @whatWasDone.
  ///
  /// In en, this message translates to:
  /// **'What was done'**
  String get whatWasDone;

  /// No description provided for @costIn.
  ///
  /// In en, this message translates to:
  /// **'Cost ({currency})'**
  String costIn(String currency);

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notes;

  /// No description provided for @invalidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get invalidNumber;

  /// No description provided for @noRecords.
  ///
  /// In en, this message translates to:
  /// **'No records yet. Add your current mileage or a service.'**
  String get noRecords;

  /// No description provided for @deleteRecordTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this record?'**
  String get deleteRecordTitle;

  /// No description provided for @odometerConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Check the odometer'**
  String get odometerConflictTitle;

  /// No description provided for @odometerConflictEarlier.
  ///
  /// In en, this message translates to:
  /// **'On {date} the odometer showed {odometer}, more than this reading.'**
  String odometerConflictEarlier(String date, String odometer);

  /// No description provided for @odometerConflictLater.
  ///
  /// In en, this message translates to:
  /// **'On {date} the odometer showed {odometer}, less than this reading.'**
  String odometerConflictLater(String date, String odometer);

  /// No description provided for @saveAnyway.
  ///
  /// In en, this message translates to:
  /// **'Save anyway'**
  String get saveAnyway;

  /// No description provided for @noMaintenanceTypes.
  ///
  /// In en, this message translates to:
  /// **'This vehicle has no maintenance types yet.'**
  String get noMaintenanceTypes;

  /// No description provided for @latestReading.
  ///
  /// In en, this message translates to:
  /// **'Last reading'**
  String get latestReading;

  /// No description provided for @estimatedNow.
  ///
  /// In en, this message translates to:
  /// **'Estimated now'**
  String get estimatedNow;

  /// No description provided for @drivingRate.
  ///
  /// In en, this message translates to:
  /// **'Driving'**
  String get drivingRate;

  /// No description provided for @perMonth.
  ///
  /// In en, this message translates to:
  /// **'{distance} {unit}/month'**
  String perMonth(String distance, String unit);

  /// No description provided for @notEnoughData.
  ///
  /// In en, this message translates to:
  /// **'Add mileage over at least two weeks to predict dates from distance.'**
  String get notEnoughData;

  /// No description provided for @statusOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get statusOverdue;

  /// No description provided for @statusDueSoon.
  ///
  /// In en, this message translates to:
  /// **'Due soon'**
  String get statusDueSoon;

  /// No description provided for @statusUnknown.
  ///
  /// In en, this message translates to:
  /// **'When was it last done? Tap to set.'**
  String get statusUnknown;

  /// No description provided for @dueOn.
  ///
  /// In en, this message translates to:
  /// **'Due {date}'**
  String dueOn(String date);

  /// No description provided for @dueAt.
  ///
  /// In en, this message translates to:
  /// **'at {odometer} {unit}'**
  String dueAt(String odometer, String unit);

  /// No description provided for @distanceLeft.
  ///
  /// In en, this message translates to:
  /// **'{distance} {unit} left'**
  String distanceLeft(String distance, String unit);

  /// No description provided for @distanceOver.
  ///
  /// In en, this message translates to:
  /// **'{distance} {unit} over'**
  String distanceOver(String distance, String unit);

  /// No description provided for @inDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{today} =1{tomorrow} other{in {count} days}}'**
  String inDays(int count);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String daysAgo(int count);

  /// No description provided for @lastDone.
  ///
  /// In en, this message translates to:
  /// **'Last: {date}, {odometer} {unit}'**
  String lastDone(String date, String odometer, String unit);

  /// No description provided for @lastDoneDate.
  ///
  /// In en, this message translates to:
  /// **'Last: {date}'**
  String lastDoneDate(String date);

  /// No description provided for @lastDoneOdometer.
  ///
  /// In en, this message translates to:
  /// **'Last: {odometer} {unit}'**
  String lastDoneOdometer(String odometer, String unit);

  /// No description provided for @invalidDate.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid date'**
  String get invalidDate;

  /// No description provided for @invalidCurrencyCode.
  ///
  /// In en, this message translates to:
  /// **'Currency code is three letters'**
  String get invalidCurrencyCode;

  /// No description provided for @invalidIntervalRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a distance or a time interval'**
  String get invalidIntervalRequired;

  /// No description provided for @invalidMaintenanceTypeRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose what was done'**
  String get invalidMaintenanceTypeRequired;

  /// No description provided for @invalidWrongVehicle.
  ///
  /// In en, this message translates to:
  /// **'That maintenance type belongs to another vehicle'**
  String get invalidWrongVehicle;

  /// No description provided for @invalidInUse.
  ///
  /// In en, this message translates to:
  /// **'It\'s used by records. Archive it instead.'**
  String get invalidInUse;

  /// No description provided for @trackedItems.
  ///
  /// In en, this message translates to:
  /// **'Tracked items'**
  String get trackedItems;

  /// No description provided for @addTrackedItem.
  ///
  /// In en, this message translates to:
  /// **'Add item'**
  String get addTrackedItem;

  /// No description provided for @editTrackedItem.
  ///
  /// In en, this message translates to:
  /// **'Edit item'**
  String get editTrackedItem;

  /// No description provided for @trackedItemSlot.
  ///
  /// In en, this message translates to:
  /// **'Group'**
  String get trackedItemSlot;

  /// No description provided for @trackedItemSlotHint.
  ///
  /// In en, this message translates to:
  /// **'Items in the same group replace each other, e.g. Tyres'**
  String get trackedItemSlotHint;

  /// No description provided for @initialDistance.
  ///
  /// In en, this message translates to:
  /// **'Distance before the app ({unit})'**
  String initialDistance(String unit);

  /// No description provided for @trackedItemsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Track how far you drive on each set of tyres, a roof rack and more.'**
  String get trackedItemsEmpty;

  /// No description provided for @suggestSummerTyres.
  ///
  /// In en, this message translates to:
  /// **'Summer tyres'**
  String get suggestSummerTyres;

  /// No description provided for @suggestWinterTyres.
  ///
  /// In en, this message translates to:
  /// **'Winter tyres'**
  String get suggestWinterTyres;

  /// No description provided for @suggestRoofRack.
  ///
  /// In en, this message translates to:
  /// **'Roof rack'**
  String get suggestRoofRack;

  /// No description provided for @slotTyres.
  ///
  /// In en, this message translates to:
  /// **'Tyres'**
  String get slotTyres;

  /// No description provided for @recordKindTracking.
  ///
  /// In en, this message translates to:
  /// **'Fit/remove'**
  String get recordKindTracking;

  /// No description provided for @addTracking.
  ///
  /// In en, this message translates to:
  /// **'Install or remove'**
  String get addTracking;

  /// No description provided for @trackingItem.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get trackingItem;

  /// No description provided for @actionInstall.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get actionInstall;

  /// No description provided for @actionRemove.
  ///
  /// In en, this message translates to:
  /// **'Removed'**
  String get actionRemove;

  /// No description provided for @trackingInstalled.
  ///
  /// In en, this message translates to:
  /// **'{item} installed'**
  String trackingInstalled(String item);

  /// No description provided for @trackingRemoved.
  ///
  /// In en, this message translates to:
  /// **'{item} removed'**
  String trackingRemoved(String item);

  /// No description provided for @invalidTrackedItemRequired.
  ///
  /// In en, this message translates to:
  /// **'Choose an item'**
  String get invalidTrackedItemRequired;

  /// No description provided for @noTrackedItems.
  ///
  /// In en, this message translates to:
  /// **'No tracked items for this vehicle yet.'**
  String get noTrackedItems;

  /// No description provided for @sectionMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Next maintenance'**
  String get sectionMaintenance;

  /// No description provided for @sectionTracking.
  ///
  /// In en, this message translates to:
  /// **'Tracking'**
  String get sectionTracking;

  /// No description provided for @installedNow.
  ///
  /// In en, this message translates to:
  /// **'On now'**
  String get installedNow;

  /// No description provided for @daysCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String daysCount(int count);

  /// No description provided for @spanNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get spanNow;

  /// No description provided for @beforeApp.
  ///
  /// In en, this message translates to:
  /// **'Before the app: {distance} {unit}'**
  String beforeApp(String distance, String unit);

  /// No description provided for @mileageReminderBanner.
  ///
  /// In en, this message translates to:
  /// **'No mileage recorded since {date}'**
  String mileageReminderBanner(String date);

  /// No description provided for @mileageReminderNever.
  ///
  /// In en, this message translates to:
  /// **'Add the current mileage to start tracking'**
  String get mileageReminderNever;

  /// No description provided for @mileageReminder.
  ///
  /// In en, this message translates to:
  /// **'Mileage reminder'**
  String get mileageReminder;

  /// No description provided for @reminderOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get reminderOff;

  /// No description provided for @afterDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{After 1 day without a record} other{After {count} days without a record}}'**
  String afterDays(int count);

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @notificationsHint.
  ///
  /// In en, this message translates to:
  /// **'Mileage and maintenance reminders'**
  String get notificationsHint;

  /// No description provided for @notifMileageTitle.
  ///
  /// In en, this message translates to:
  /// **'Time to add your mileage'**
  String get notifMileageTitle;

  /// No description provided for @notifMileageBody.
  ///
  /// In en, this message translates to:
  /// **'Open RustyBucket and enter the odometer reading.'**
  String get notifMileageBody;

  /// No description provided for @notifMaintenanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Maintenance due soon'**
  String get notifMaintenanceTitle;

  /// No description provided for @notifMaintenanceBody.
  ///
  /// In en, this message translates to:
  /// **'Open RustyBucket to see what\'s due.'**
  String get notifMaintenanceBody;

  /// No description provided for @notifChannel.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get notifChannel;

  /// No description provided for @settingsReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get settingsReminders;

  /// No description provided for @backupChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking backup…'**
  String get backupChecking;

  /// No description provided for @backupCreating.
  ///
  /// In en, this message translates to:
  /// **'Creating backup…'**
  String get backupCreating;

  /// No description provided for @backupEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get backupEnterPassword;

  /// No description provided for @backupPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'This password protects the backup file. You\'ll need it to restore; it can\'t be recovered.'**
  String get backupPasswordHint;

  /// No description provided for @backupPasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup password'**
  String get backupPasswordTitle;

  /// No description provided for @backupRestoring.
  ///
  /// In en, this message translates to:
  /// **'Restoring…'**
  String get backupRestoring;

  /// No description provided for @backupSaved.
  ///
  /// In en, this message translates to:
  /// **'Backup saved'**
  String get backupSaved;

  /// No description provided for @backupSummary.
  ///
  /// In en, this message translates to:
  /// **'Created {date}\nVehicles: {vehicles} · Records: {records}'**
  String backupSummary(String date, int vehicles, int records);

  /// No description provided for @backupWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong backup password'**
  String get backupWrongPassword;

  /// No description provided for @invalidEmptyPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter the password'**
  String get invalidEmptyPassword;

  /// No description provided for @restoreDone.
  ///
  /// In en, this message translates to:
  /// **'Restored. Records: {count}'**
  String restoreDone(int count);

  /// No description provided for @restoreMerge.
  ///
  /// In en, this message translates to:
  /// **'Merge'**
  String get restoreMerge;

  /// No description provided for @restoreMergeHint.
  ///
  /// In en, this message translates to:
  /// **'Add what\'s missing; where both have a record, keep the more recent one'**
  String get restoreMergeHint;

  /// No description provided for @restoreReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get restoreReplace;

  /// No description provided for @restoreReplaceConfirm.
  ///
  /// In en, this message translates to:
  /// **'Everything currently in the app will be replaced by the backup. This can\'t be undone.'**
  String get restoreReplaceConfirm;

  /// No description provided for @restoreReplaceConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace all data?'**
  String get restoreReplaceConfirmTitle;

  /// No description provided for @restoreReplaceHint.
  ///
  /// In en, this message translates to:
  /// **'Delete the current data and use the backup\'s'**
  String get restoreReplaceHint;

  /// No description provided for @restoreTitle.
  ///
  /// In en, this message translates to:
  /// **'Restore backup'**
  String get restoreTitle;

  /// No description provided for @settingsSync.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get settingsSync;

  /// No description provided for @syncAccount.
  ///
  /// In en, this message translates to:
  /// **'{login} on {server}'**
  String syncAccount(String login, String server);

  /// No description provided for @syncAccountGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google Drive · {email}'**
  String syncAccountGoogle(String email);

  /// No description provided for @syncAppPassword.
  ///
  /// In en, this message translates to:
  /// **'App password'**
  String get syncAppPassword;

  /// No description provided for @syncAppPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Create one in Nextcloud → Settings → Security'**
  String get syncAppPasswordHint;

  /// No description provided for @syncCameraDenied.
  ///
  /// In en, this message translates to:
  /// **'RustyBucket needs camera access to scan the code. You can paste the code instead.'**
  String get syncCameraDenied;

  /// No description provided for @syncClockWarning.
  ///
  /// In en, this message translates to:
  /// **'Another device\'s clock is more than a day ahead. Check the date and time on your devices.'**
  String get syncClockWarning;

  /// No description provided for @syncCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get syncCodeCopied;

  /// No description provided for @syncConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect Nextcloud'**
  String get syncConnect;

  /// No description provided for @syncConnectAction.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get syncConnectAction;

  /// No description provided for @syncConnectGoogle.
  ///
  /// In en, this message translates to:
  /// **'Connect Google Drive'**
  String get syncConnectGoogle;

  /// No description provided for @syncConnectGoogleHint.
  ///
  /// In en, this message translates to:
  /// **'In a hidden app folder, apart from your files'**
  String get syncConnectGoogleHint;

  /// No description provided for @syncConnectHint.
  ///
  /// In en, this message translates to:
  /// **'Start syncing this device\'s data'**
  String get syncConnectHint;

  /// No description provided for @syncCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get syncCopyCode;

  /// No description provided for @syncDeviceName.
  ///
  /// In en, this message translates to:
  /// **'Name of this device'**
  String get syncDeviceName;

  /// No description provided for @syncDeviceRemoved.
  ///
  /// In en, this message translates to:
  /// **'{name} was removed from sync'**
  String syncDeviceRemoved(String name);

  /// No description provided for @syncDevices.
  ///
  /// In en, this message translates to:
  /// **'Devices'**
  String get syncDevices;

  /// No description provided for @syncDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get syncDisconnect;

  /// No description provided for @syncDisconnectConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop syncing on this device and sign out? Your data stays on this device and on your other devices.'**
  String get syncDisconnectConfirm;

  /// No description provided for @syncErasedOn.
  ///
  /// In en, this message translates to:
  /// **'Erased {date}'**
  String syncErasedOn(String date);

  /// No description provided for @syncEraseWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting to erase: happens the next time it\'s unlocked and online'**
  String get syncEraseWaiting;

  /// No description provided for @syncEraseWaitingNextcloud.
  ///
  /// In en, this message translates to:
  /// **'Waiting to erase: happens the next time it\'s unlocked and online. Revoke its app password after that.'**
  String get syncEraseWaitingNextcloud;

  /// No description provided for @syncGoogleBrowserDone.
  ///
  /// In en, this message translates to:
  /// **'Signed in. You can close this tab and go back to RustyBucket.'**
  String get syncGoogleBrowserDone;

  /// No description provided for @syncGoogleIntro.
  ///
  /// In en, this message translates to:
  /// **'RustyBucket can only see its own hidden folder in your Google Drive, not your files. What it stores there is encrypted and counts against your Google storage.'**
  String get syncGoogleIntro;

  /// No description provided for @syncGoogleSignInAgain.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Google again'**
  String get syncGoogleSignInAgain;

  /// No description provided for @syncIntro.
  ///
  /// In en, this message translates to:
  /// **'Your data is encrypted on this device before it is uploaded. Nextcloud, RustyLocker or Google Drive only store files they can\'t read.'**
  String get syncIntro;

  /// No description provided for @syncJoinAction.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get syncJoinAction;

  /// No description provided for @syncJoined.
  ///
  /// In en, this message translates to:
  /// **'Joined. This device now syncs.'**
  String get syncJoined;

  /// No description provided for @syncJoinWithCode.
  ///
  /// In en, this message translates to:
  /// **'Join with a code'**
  String get syncJoinWithCode;

  /// No description provided for @syncJoinWithCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Another device already syncs: scan or paste its code'**
  String get syncJoinWithCodeHint;

  /// No description provided for @syncLogin.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get syncLogin;

  /// No description provided for @syncNeverSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get syncNeverSynced;

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncPairDevice.
  ///
  /// In en, this message translates to:
  /// **'Pair a device'**
  String get syncPairDevice;

  /// No description provided for @syncPairDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Show the code another device scans to join'**
  String get syncPairDeviceHint;

  /// No description provided for @syncPairingCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get syncPairingCode;

  /// No description provided for @syncPairSteps.
  ///
  /// In en, this message translates to:
  /// **'On the other device: install RustyBucket, open Settings → Sync → Join with a code, and scan this code or paste it.'**
  String get syncPairSteps;

  /// No description provided for @syncPairWarning.
  ///
  /// In en, this message translates to:
  /// **'This code gives full access to your financial data. Only show it to your own devices.'**
  String get syncPairWarning;

  /// No description provided for @syncPasteCodeHint.
  ///
  /// In en, this message translates to:
  /// **'Paste the code shown on your other device'**
  String get syncPasteCodeHint;

  /// No description provided for @syncRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get syncRemove;

  /// No description provided for @syncRemovedDevices.
  ///
  /// In en, this message translates to:
  /// **'Removed devices'**
  String get syncRemovedDevices;

  /// No description provided for @syncRemoveDevice.
  ///
  /// In en, this message translates to:
  /// **'Remove from sync'**
  String get syncRemoveDevice;

  /// No description provided for @syncRemoveDeviceConfirm.
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t receive anything synced from now on. What it already has stays on it.\n\nFirst revoke its app password in Nextcloud → Settings → Security (\"RustyBucket ({name})\"), so it can\'t reach the server any more.'**
  String syncRemoveDeviceConfirm(String name);

  /// No description provided for @syncRemoveDeviceConfirmGoogle.
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t receive anything synced from now on. What it already has stays on it.\n\nIt can still reach the encrypted files on Google Drive, but can\'t read anything written after the removal.'**
  String syncRemoveDeviceConfirmGoogle(String name);

  /// No description provided for @syncRemoveDeviceEraseConfirm.
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t receive anything synced from now on, and it erases everything RustyBucket keeps on it the next time it\'s unlocked and online. Anything it hasn\'t synced yet is lost; what it synced stays in the group.\n\nDon\'t revoke its app password in Nextcloud until it shows as erased here: it must reach the server to learn about the erase.'**
  String syncRemoveDeviceEraseConfirm(String name);

  /// No description provided for @syncRemoveDeviceEraseConfirmGoogle.
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t receive anything synced from now on, and it erases everything RustyBucket keeps on it the next time it\'s unlocked and online. Anything it hasn\'t synced yet is lost; what it synced stays in the group.'**
  String syncRemoveDeviceEraseConfirmGoogle(String name);

  /// No description provided for @syncRemoveDeviceTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String syncRemoveDeviceTitle(String name);

  /// No description provided for @syncRemoveEraseOption.
  ///
  /// In en, this message translates to:
  /// **'Also erase its RustyBucket data'**
  String get syncRemoveEraseOption;

  /// No description provided for @syncRunning.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get syncRunning;

  /// No description provided for @syncScanCode.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get syncScanCode;

  /// No description provided for @syncServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get syncServerUrl;

  /// No description provided for @syncServerUrlHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. cloud.example.com'**
  String get syncServerUrlHint;

  /// No description provided for @syncSignInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Sign in with the browser'**
  String get syncSignInBrowser;

  /// No description provided for @syncSignInGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Google'**
  String get syncSignInGoogle;

  /// No description provided for @syncSignInToJoin.
  ///
  /// In en, this message translates to:
  /// **'Sign in to {server} to join'**
  String syncSignInToJoin(String server);

  /// No description provided for @syncSignInToJoinGoogle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to Google as {email} to join'**
  String syncSignInToJoinGoogle(String email);

  /// No description provided for @syncStarted.
  ///
  /// In en, this message translates to:
  /// **'Sync is on. Pair your other devices with a code.'**
  String get syncStarted;

  /// No description provided for @syncStartNew.
  ///
  /// In en, this message translates to:
  /// **'Start sync with this device\'s data'**
  String get syncStartNew;

  /// No description provided for @syncStartNewHint.
  ///
  /// In en, this message translates to:
  /// **'Your other devices then join with a code'**
  String get syncStartNewHint;

  /// No description provided for @syncThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get syncThisDevice;

  /// No description provided for @syncTileLastSync.
  ///
  /// In en, this message translates to:
  /// **'Last synced {time}'**
  String syncTileLastSync(String time);

  /// No description provided for @syncUseAppPassword.
  ///
  /// In en, this message translates to:
  /// **'Use an app password instead'**
  String get syncUseAppPassword;

  /// No description provided for @syncWaitingForBrowser.
  ///
  /// In en, this message translates to:
  /// **'Finish signing in in the browser, then come back here.'**
  String get syncWaitingForBrowser;

  /// No description provided for @syncTileNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Keep your devices in step through Nextcloud or Google Drive'**
  String get syncTileNotSetUp;

  /// No description provided for @createBackup.
  ///
  /// In en, this message translates to:
  /// **'Create backup'**
  String get createBackup;

  /// No description provided for @createBackupHint.
  ///
  /// In en, this message translates to:
  /// **'An encrypted file protected by its own password'**
  String get createBackupHint;

  /// No description provided for @restoreFromBackup.
  ///
  /// In en, this message translates to:
  /// **'Restore from backup'**
  String get restoreFromBackup;

  /// No description provided for @restoreFromBackupHint.
  ///
  /// In en, this message translates to:
  /// **'Merge with or replace the current data'**
  String get restoreFromBackupHint;

  /// No description provided for @settingsBackup.
  ///
  /// In en, this message translates to:
  /// **'Backup'**
  String get settingsBackup;

  /// No description provided for @erasedTitle.
  ///
  /// In en, this message translates to:
  /// **'Data erased'**
  String get erasedTitle;

  /// No description provided for @erasedBody.
  ///
  /// In en, this message translates to:
  /// **'This device was removed from sync by {name} and its RustyBucket data was erased.'**
  String erasedBody(String name);

  /// No description provided for @erasedBodyUnknown.
  ///
  /// In en, this message translates to:
  /// **'This device was removed from sync by another device and its RustyBucket data was erased.'**
  String get erasedBodyUnknown;

  /// No description provided for @invalidNotABackup.
  ///
  /// In en, this message translates to:
  /// **'This file isn\'t a RustyBucket backup or is damaged'**
  String get invalidNotABackup;

  /// No description provided for @errSyncOffline.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check your connection.'**
  String get errSyncOffline;

  /// No description provided for @errSyncUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'Nextcloud rejected the login. Disconnect and sign in again.'**
  String get errSyncUnauthorized;

  /// No description provided for @errSyncServerFull.
  ///
  /// In en, this message translates to:
  /// **'Your sync storage is full.'**
  String get errSyncServerFull;

  /// No description provided for @errSyncServer.
  ///
  /// In en, this message translates to:
  /// **'The server reported an error. Try again later.'**
  String get errSyncServer;

  /// No description provided for @errSyncProtocol.
  ///
  /// In en, this message translates to:
  /// **'The server answered unexpectedly. Is this a Nextcloud server?'**
  String get errSyncProtocol;

  /// No description provided for @errSyncCertificateExpired.
  ///
  /// In en, this message translates to:
  /// **'The server\'s certificate has expired. Renew it on the server; RustyBucket won\'t connect until then.'**
  String get errSyncCertificateExpired;

  /// No description provided for @errSyncCertificateUntrusted.
  ///
  /// In en, this message translates to:
  /// **'The server\'s certificate isn\'t trusted. RustyBucket only connects to servers with a valid certificate.'**
  String get errSyncCertificateUntrusted;

  /// No description provided for @errSyncInsecure.
  ///
  /// In en, this message translates to:
  /// **'Use an https:// address.'**
  String get errSyncInsecure;

  /// No description provided for @errSyncWrongKey.
  ///
  /// In en, this message translates to:
  /// **'The code doesn\'t match the sync data on the server.'**
  String get errSyncWrongKey;

  /// No description provided for @errSyncGroupMissing.
  ///
  /// In en, this message translates to:
  /// **'This sync wasn\'t found on the server. Was it deleted, or are you signed in to another account?'**
  String get errSyncGroupMissing;

  /// No description provided for @errSyncCorrupt.
  ///
  /// In en, this message translates to:
  /// **'Sync data on the server is damaged.'**
  String get errSyncCorrupt;

  /// No description provided for @errSyncUpdateRequired.
  ///
  /// In en, this message translates to:
  /// **'Another device uses a newer RustyBucket. Update the app to keep syncing.'**
  String get errSyncUpdateRequired;

  /// No description provided for @errSyncMissingData.
  ///
  /// In en, this message translates to:
  /// **'Some sync data is missing on the server. Try again later.'**
  String get errSyncMissingData;

  /// No description provided for @errSyncInvalidCode.
  ///
  /// In en, this message translates to:
  /// **'That\'s not a RustyBucket pairing code.'**
  String get errSyncInvalidCode;

  /// No description provided for @errSyncWrongServer.
  ///
  /// In en, this message translates to:
  /// **'This code belongs to another Nextcloud server. Disconnect first.'**
  String get errSyncWrongServer;

  /// No description provided for @errSyncNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Sync isn\'t set up on this device.'**
  String get errSyncNotConfigured;

  /// No description provided for @errSyncNotFound.
  ///
  /// In en, this message translates to:
  /// **'Not found on the server. Check the address.'**
  String get errSyncNotFound;

  /// No description provided for @errSyncRemoved.
  ///
  /// In en, this message translates to:
  /// **'This device was removed from sync on another device. Disconnect; to sync again, join with a new code.'**
  String get errSyncRemoved;

  /// No description provided for @errSyncRotationUntrusted.
  ///
  /// In en, this message translates to:
  /// **'A key change on the server couldn\'t be verified, so sync stopped to protect your data.'**
  String get errSyncRotationUntrusted;

  /// No description provided for @errSyncGoogleSignIn.
  ///
  /// In en, this message translates to:
  /// **'Google needs you to sign in again.'**
  String get errSyncGoogleSignIn;

  /// No description provided for @errSyncWrongAccount.
  ///
  /// In en, this message translates to:
  /// **'This code belongs to another Google account. Disconnect first.'**
  String get errSyncWrongAccount;

  /// No description provided for @errSyncWrongStorage.
  ///
  /// In en, this message translates to:
  /// **'This code is for another kind of storage (Nextcloud or Google Drive). Disconnect first.'**
  String get errSyncWrongStorage;

  /// No description provided for @errSyncCancelled.
  ///
  /// In en, this message translates to:
  /// **'Sign-in cancelled.'**
  String get errSyncCancelled;

  /// No description provided for @errSyncErased.
  ///
  /// In en, this message translates to:
  /// **'This device was removed from sync and its data erased.'**
  String get errSyncErased;

  /// No description provided for @syncJoinExisting.
  ///
  /// In en, this message translates to:
  /// **'Join existing sync'**
  String get syncJoinExisting;

  /// No description provided for @fuelUnit.
  ///
  /// In en, this message translates to:
  /// **'Fuel unit'**
  String get fuelUnit;

  /// No description provided for @unitLitre.
  ///
  /// In en, this message translates to:
  /// **'l'**
  String get unitLitre;

  /// No description provided for @unitGallon.
  ///
  /// In en, this message translates to:
  /// **'gal'**
  String get unitGallon;

  /// No description provided for @unitKwh.
  ///
  /// In en, this message translates to:
  /// **'kWh'**
  String get unitKwh;

  /// No description provided for @consumptionPer100.
  ///
  /// In en, this message translates to:
  /// **'{value} {fuel}/100 {distance}'**
  String consumptionPer100(String value, String fuel, String distance);

  /// No description provided for @consumptionMpg.
  ///
  /// In en, this message translates to:
  /// **'{value} mpg'**
  String consumptionMpg(String value);

  /// No description provided for @consumptionPerUnit.
  ///
  /// In en, this message translates to:
  /// **'{value} {distance}/{fuel}'**
  String consumptionPerUnit(String value, String distance, String fuel);

  /// No description provided for @recordKindFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get recordKindFuel;

  /// No description provided for @recordKindExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get recordKindExpense;

  /// No description provided for @categoryInsurance.
  ///
  /// In en, this message translates to:
  /// **'Insurance'**
  String get categoryInsurance;

  /// No description provided for @categoryTax.
  ///
  /// In en, this message translates to:
  /// **'Tax'**
  String get categoryTax;

  /// No description provided for @categoryParking.
  ///
  /// In en, this message translates to:
  /// **'Parking'**
  String get categoryParking;

  /// No description provided for @categoryWash.
  ///
  /// In en, this message translates to:
  /// **'Wash'**
  String get categoryWash;

  /// No description provided for @categoryParts.
  ///
  /// In en, this message translates to:
  /// **'Parts'**
  String get categoryParts;

  /// No description provided for @categoryTolls.
  ///
  /// In en, this message translates to:
  /// **'Tolls'**
  String get categoryTolls;

  /// No description provided for @categoryFines.
  ///
  /// In en, this message translates to:
  /// **'Fines'**
  String get categoryFines;

  /// No description provided for @categoryOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get categoryOther;

  /// No description provided for @addFuel.
  ///
  /// In en, this message translates to:
  /// **'Fill-up'**
  String get addFuel;

  /// No description provided for @addExpense.
  ///
  /// In en, this message translates to:
  /// **'Expense'**
  String get addExpense;

  /// No description provided for @odometerOptional.
  ///
  /// In en, this message translates to:
  /// **'Odometer ({unit}, optional)'**
  String odometerOptional(String unit);

  /// No description provided for @fuelQuantity.
  ///
  /// In en, this message translates to:
  /// **'Amount ({unit})'**
  String fuelQuantity(String unit);

  /// No description provided for @invalidFuelQuantityRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount filled'**
  String get invalidFuelQuantityRequired;

  /// No description provided for @fuelFull.
  ///
  /// In en, this message translates to:
  /// **'Full tank'**
  String get fuelFull;

  /// No description provided for @fuelFullHint.
  ///
  /// In en, this message translates to:
  /// **'Filled to the top: consumption is measured between full tanks'**
  String get fuelFullHint;

  /// No description provided for @fuelMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed earlier fill-ups'**
  String get fuelMissed;

  /// No description provided for @fuelMissedHint.
  ///
  /// In en, this message translates to:
  /// **'Some fill-ups before this one weren\'t entered'**
  String get fuelMissedHint;

  /// No description provided for @expenseCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get expenseCategory;

  /// No description provided for @invalidCostRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter the amount'**
  String get invalidCostRequired;

  /// No description provided for @pricePerUnit.
  ///
  /// In en, this message translates to:
  /// **'{price} per {unit}'**
  String pricePerUnit(String price, String unit);

  /// No description provided for @invalidFuelUnitInUse.
  ///
  /// In en, this message translates to:
  /// **'The fuel unit can\'t change once there are fill-ups'**
  String get invalidFuelUnitInUse;

  /// No description provided for @fuelPartial.
  ///
  /// In en, this message translates to:
  /// **'partial'**
  String get fuelPartial;

  /// No description provided for @sectionFuel.
  ///
  /// In en, this message translates to:
  /// **'Fuel'**
  String get sectionFuel;

  /// No description provided for @sectionCosts.
  ///
  /// In en, this message translates to:
  /// **'Costs'**
  String get sectionCosts;

  /// No description provided for @fuelAverageOver.
  ///
  /// In en, this message translates to:
  /// **'Average over {distance} {unit}'**
  String fuelAverageOver(String distance, String unit);

  /// No description provided for @fuelNeedsTwoFull.
  ///
  /// In en, this message translates to:
  /// **'Consumption needs two full-tank fill-ups'**
  String get fuelNeedsTwoFull;

  /// No description provided for @fuelLastSpan.
  ///
  /// In en, this message translates to:
  /// **'Last: {from} – {to}'**
  String fuelLastSpan(String from, String to);

  /// No description provided for @fuelBought.
  ///
  /// In en, this message translates to:
  /// **'{quantity} {unit} in {count, plural, =1{1 fill-up} other{{count} fill-ups}}'**
  String fuelBought(String quantity, String unit, int count);

  /// No description provided for @pricePerUnitAverage.
  ///
  /// In en, this message translates to:
  /// **'average {price} per {unit}'**
  String pricePerUnitAverage(String price, String unit);

  /// No description provided for @costsLast12Months.
  ///
  /// In en, this message translates to:
  /// **'Last 12 months'**
  String get costsLast12Months;

  /// No description provided for @costsAllTime.
  ///
  /// In en, this message translates to:
  /// **'All time'**
  String get costsAllTime;

  /// No description provided for @costPer100.
  ///
  /// In en, this message translates to:
  /// **'{amount} per 100 {unit}'**
  String costPer100(String amount, String unit);

  /// No description provided for @fuelCostPer100.
  ///
  /// In en, this message translates to:
  /// **'Fuel: {amount} per 100 {unit}'**
  String fuelCostPer100(String amount, String unit);

  /// No description provided for @exportCsv.
  ///
  /// In en, this message translates to:
  /// **'Export to CSV'**
  String get exportCsv;

  /// No description provided for @exportCsvHint.
  ///
  /// In en, this message translates to:
  /// **'Records as a spreadsheet file'**
  String get exportCsvHint;

  /// No description provided for @vehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicle;

  /// No description provided for @allVehicles.
  ///
  /// In en, this message translates to:
  /// **'All vehicles'**
  String get allVehicles;

  /// No description provided for @exportFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get exportFrom;

  /// No description provided for @exportTo.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get exportTo;

  /// No description provided for @exportAnyDate.
  ///
  /// In en, this message translates to:
  /// **'Any'**
  String get exportAnyDate;

  /// No description provided for @exportKinds.
  ///
  /// In en, this message translates to:
  /// **'Records'**
  String get exportKinds;

  /// No description provided for @exportHint.
  ///
  /// In en, this message translates to:
  /// **'One row per record, all kinds in one file. Amounts in each vehicle\'s currency, distances in its unit.'**
  String get exportHint;

  /// No description provided for @exportSave.
  ///
  /// In en, this message translates to:
  /// **'Export'**
  String get exportSave;

  /// No description provided for @exportDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Exported, no records matched} =1{Exported 1 record} other{Exported {count} records}}'**
  String exportDone(int count);

  /// No description provided for @recordKindRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get recordKindRepair;

  /// No description provided for @addRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair or upgrade'**
  String get addRepair;

  /// No description provided for @repairTitle.
  ///
  /// In en, this message translates to:
  /// **'What was done'**
  String get repairTitle;

  /// No description provided for @repairTitleHintRepair.
  ///
  /// In en, this message translates to:
  /// **'e.g. Replaced alternator'**
  String get repairTitleHintRepair;

  /// No description provided for @repairTitleHintUpgrade.
  ///
  /// In en, this message translates to:
  /// **'e.g. Fitted dashcam'**
  String get repairTitleHintUpgrade;

  /// No description provided for @invalidRepairTitleRequired.
  ///
  /// In en, this message translates to:
  /// **'Say what was done'**
  String get invalidRepairTitleRequired;

  /// No description provided for @repairWorkRepair.
  ///
  /// In en, this message translates to:
  /// **'Repair'**
  String get repairWorkRepair;

  /// No description provided for @repairWorkUpgrade.
  ///
  /// In en, this message translates to:
  /// **'Upgrade'**
  String get repairWorkUpgrade;

  /// No description provided for @costsRepairs.
  ///
  /// In en, this message translates to:
  /// **'Repairs'**
  String get costsRepairs;

  /// No description provided for @costsUpgrades.
  ///
  /// In en, this message translates to:
  /// **'Upgrades'**
  String get costsUpgrades;

  /// No description provided for @odometerEstimated.
  ///
  /// In en, this message translates to:
  /// **'Leave empty if unknown: the estimate is used'**
  String get odometerEstimated;

  /// No description provided for @syncConnectLocker.
  ///
  /// In en, this message translates to:
  /// **'Connect RustyLocker'**
  String get syncConnectLocker;

  /// No description provided for @syncConnectLockerHint.
  ///
  /// In en, this message translates to:
  /// **'Your own sync server'**
  String get syncConnectLockerHint;

  /// No description provided for @syncLockerIntro.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your RustyLocker account. The password is used once: the server gives this device its own access, which you can revoke in RustyLocker\'s web page under Devices.'**
  String get syncLockerIntro;

  /// No description provided for @syncLockerServerHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. locker.example.com:8443'**
  String get syncLockerServerHint;

  /// No description provided for @syncPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get syncPassword;

  /// No description provided for @syncLiveSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced changes from another device'**
  String get syncLiveSynced;

  /// No description provided for @errSyncLockerUnauthorized.
  ///
  /// In en, this message translates to:
  /// **'RustyLocker rejected the login. Check the username and password, or disconnect and sign in again.'**
  String get errSyncLockerUnauthorized;

  /// No description provided for @errSyncLockerProtocol.
  ///
  /// In en, this message translates to:
  /// **'The server answered unexpectedly. Is this a RustyLocker server?'**
  String get errSyncLockerProtocol;

  /// No description provided for @syncRemoveDeviceConfirmLocker.
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t receive anything synced from now on. What it already has stays on it.\n\nFirst revoke it in RustyLocker\'s web page under Devices (\"RustyBucket on {name}\"), so it can\'t reach the server any more.'**
  String syncRemoveDeviceConfirmLocker(String name);

  /// No description provided for @syncRemoveDeviceEraseConfirmLocker.
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t receive anything synced from now on, and it erases everything RustyBucket keeps on it the next time it\'s unlocked and online. Anything it hasn\'t synced yet is lost; what it synced stays in the group.\n\nDon\'t revoke it in RustyLocker until it shows as erased here: it must reach the server to learn about the erase.'**
  String syncRemoveDeviceEraseConfirmLocker(String name);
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
