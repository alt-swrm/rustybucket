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
  String get aboutCommit => 'Commit';

  @override
  String get secretChanged => 'PIN or password changed';

  @override
  String get presetEngineOil => 'Engine oil & filter';

  @override
  String get presetAirFilter => 'Air filter';

  @override
  String get presetCabinFilter => 'Cabin filter';

  @override
  String get presetFuelFilter => 'Fuel filter';

  @override
  String get presetSparkPlugs => 'Spark plugs';

  @override
  String get presetBrakeFluid => 'Brake fluid';

  @override
  String get presetBrakePads => 'Brake pads';

  @override
  String get presetCoolant => 'Coolant';

  @override
  String get presetTransmissionFluid => 'Transmission fluid';

  @override
  String get presetTimingBelt => 'Timing belt';

  @override
  String get vehicles => 'Vehicles';

  @override
  String get addVehicle => 'Add vehicle';

  @override
  String get editVehicle => 'Edit vehicle';

  @override
  String get firstVehicleTitle => 'Add your first vehicle';

  @override
  String get firstVehicleBody =>
      'Records, maintenance and reports are kept per vehicle.';

  @override
  String get vehicleName => 'Name';

  @override
  String get vehicleNameHint => 'e.g. Family car';

  @override
  String get vehicleMake => 'Make';

  @override
  String get vehicleModel => 'Model';

  @override
  String get vehicleYear => 'Year';

  @override
  String get vehiclePlate => 'Licence plate';

  @override
  String get vehicleVin => 'VIN';

  @override
  String get distanceUnit => 'Distance unit';

  @override
  String get unitKm => 'km';

  @override
  String get unitMi => 'mi';

  @override
  String get distanceUnitFixed => 'Can\'t be changed later';

  @override
  String get currency => 'Currency';

  @override
  String get currencyHint => 'Three letters, e.g. EUR';

  @override
  String get presetTypesTitle => 'Maintenance to track';

  @override
  String get presetTypesHint =>
      'Intervals can be adjusted later in Maintenance types.';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Restore from archive';

  @override
  String get archived => 'Archived';

  @override
  String get delete => 'Delete';

  @override
  String deleteNamed(String name) {
    return 'Delete $name?';
  }

  @override
  String get deleteVehicleBody =>
      'All its records and maintenance types will be deleted.';

  @override
  String get maintenanceTypes => 'Maintenance types';

  @override
  String get addMaintenanceType => 'Add maintenance type';

  @override
  String get editMaintenanceType => 'Edit maintenance type';

  @override
  String intervalDistance(String unit) {
    return 'Every ($unit)';
  }

  @override
  String get intervalMonths => 'Every (months)';

  @override
  String get intervalHint => 'Fill in one or both: whichever comes first';

  @override
  String get lastDoneBeforeApp => 'Last done before the app';

  @override
  String get lastDoneBeforeAppHint =>
      'If it was done before your first record here';

  @override
  String get date => 'Date';

  @override
  String odometerUnit(String unit) {
    return 'Odometer ($unit)';
  }

  @override
  String get clear => 'Clear';

  @override
  String everyDistance(String distance, String unit) {
    return 'every $distance $unit';
  }

  @override
  String everyMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'every $count months',
      one: 'every month',
    );
    return '$_temp0';
  }

  @override
  String get orSeparator => ' or ';

  @override
  String get addMileage => 'Add mileage';

  @override
  String get addMaintenance => 'Add maintenance';

  @override
  String get editRecord => 'Edit record';

  @override
  String get recordKindMileage => 'Mileage';

  @override
  String get recordKindMaintenance => 'Maintenance';

  @override
  String get odometerRequired => 'Enter the odometer reading';

  @override
  String get whatWasDone => 'What was done';

  @override
  String costIn(String currency) {
    return 'Cost ($currency)';
  }

  @override
  String get notes => 'Notes';

  @override
  String get invalidNumber => 'Enter a number';

  @override
  String get noRecords =>
      'No records yet. Add your current mileage or a service.';

  @override
  String get deleteRecordTitle => 'Delete this record?';

  @override
  String get odometerConflictTitle => 'Check the odometer';

  @override
  String odometerConflictEarlier(String date, String odometer) {
    return 'On $date the odometer showed $odometer, more than this reading.';
  }

  @override
  String odometerConflictLater(String date, String odometer) {
    return 'On $date the odometer showed $odometer, less than this reading.';
  }

  @override
  String get saveAnyway => 'Save anyway';

  @override
  String get noMaintenanceTypes => 'This vehicle has no maintenance types yet.';

  @override
  String get latestReading => 'Last reading';

  @override
  String get estimatedNow => 'Estimated now';

  @override
  String get drivingRate => 'Driving';

  @override
  String perMonth(String distance, String unit) {
    return '$distance $unit/month';
  }

  @override
  String get notEnoughData =>
      'Add mileage over at least two weeks to predict dates from distance.';

  @override
  String get statusOverdue => 'Overdue';

  @override
  String get statusDueSoon => 'Due soon';

  @override
  String get statusUnknown => 'When was it last done? Tap to set.';

  @override
  String dueOn(String date) {
    return 'Due $date';
  }

  @override
  String dueAt(String odometer, String unit) {
    return 'at $odometer $unit';
  }

  @override
  String distanceLeft(String distance, String unit) {
    return '$distance $unit left';
  }

  @override
  String distanceOver(String distance, String unit) {
    return '$distance $unit over';
  }

  @override
  String inDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count days',
      one: 'tomorrow',
      zero: 'today',
    );
    return '$_temp0';
  }

  @override
  String daysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String lastDone(String date, String odometer, String unit) {
    return 'Last: $date, $odometer $unit';
  }

  @override
  String lastDoneDate(String date) {
    return 'Last: $date';
  }

  @override
  String lastDoneOdometer(String odometer, String unit) {
    return 'Last: $odometer $unit';
  }

  @override
  String get invalidDate => 'Enter a valid date';

  @override
  String get invalidCurrencyCode => 'Currency code is three letters';

  @override
  String get invalidIntervalRequired => 'Enter a distance or a time interval';

  @override
  String get invalidMaintenanceTypeRequired => 'Choose what was done';

  @override
  String get invalidWrongVehicle =>
      'That maintenance type belongs to another vehicle';

  @override
  String get invalidInUse => 'It\'s used by records. Archive it instead.';

  @override
  String get trackedItems => 'Tracked items';

  @override
  String get addTrackedItem => 'Add item';

  @override
  String get editTrackedItem => 'Edit item';

  @override
  String get trackedItemSlot => 'Group';

  @override
  String get trackedItemSlotHint =>
      'Items in the same group replace each other, e.g. Tyres';

  @override
  String initialDistance(String unit) {
    return 'Distance before the app ($unit)';
  }

  @override
  String get trackedItemsEmpty =>
      'Track how far you drive on each set of tyres, a roof rack and more.';

  @override
  String get suggestSummerTyres => 'Summer tyres';

  @override
  String get suggestWinterTyres => 'Winter tyres';

  @override
  String get suggestRoofRack => 'Roof rack';

  @override
  String get slotTyres => 'Tyres';

  @override
  String get recordKindTracking => 'Fit/remove';

  @override
  String get addTracking => 'Install or remove';

  @override
  String get trackingItem => 'Item';

  @override
  String get actionInstall => 'Installed';

  @override
  String get actionRemove => 'Removed';

  @override
  String trackingInstalled(String item) {
    return '$item installed';
  }

  @override
  String trackingRemoved(String item) {
    return '$item removed';
  }

  @override
  String get invalidTrackedItemRequired => 'Choose an item';

  @override
  String get noTrackedItems => 'No tracked items for this vehicle yet.';

  @override
  String get sectionMaintenance => 'Next maintenance';

  @override
  String get sectionTracking => 'Tracking';

  @override
  String get installedNow => 'On now';

  @override
  String daysCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get spanNow => 'now';

  @override
  String beforeApp(String distance, String unit) {
    return 'Before the app: $distance $unit';
  }

  @override
  String mileageReminderBanner(String date) {
    return 'No mileage recorded since $date';
  }

  @override
  String get mileageReminderNever =>
      'Add the current mileage to start tracking';

  @override
  String get mileageReminder => 'Mileage reminder';

  @override
  String get reminderOff => 'Off';

  @override
  String afterDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'After $count days without a record',
      one: 'After 1 day without a record',
    );
    return '$_temp0';
  }

  @override
  String get notifications => 'Notifications';

  @override
  String get notificationsHint => 'Mileage and maintenance reminders';

  @override
  String get notifMileageTitle => 'Time to add your mileage';

  @override
  String get notifMileageBody =>
      'Open RustyBucket and enter the odometer reading.';

  @override
  String get notifMaintenanceTitle => 'Maintenance due soon';

  @override
  String get notifMaintenanceBody => 'Open RustyBucket to see what\'s due.';

  @override
  String get notifChannel => 'Reminders';

  @override
  String get settingsReminders => 'Reminders';
}
