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

  @override
  String get backupChecking => 'Checking backup…';

  @override
  String get backupCreating => 'Creating backup…';

  @override
  String get backupEnterPassword => 'Backup password';

  @override
  String get backupPasswordHint =>
      'This password protects the backup file. You\'ll need it to restore; it can\'t be recovered.';

  @override
  String get backupPasswordTitle => 'Backup password';

  @override
  String get backupRestoring => 'Restoring…';

  @override
  String get backupSaved => 'Backup saved';

  @override
  String backupSummary(String date, int vehicles, int records) {
    return 'Created $date\nVehicles: $vehicles · Records: $records';
  }

  @override
  String get backupWrongPassword => 'Wrong backup password';

  @override
  String get invalidEmptyPassword => 'Enter the password';

  @override
  String restoreDone(int count) {
    return 'Restored. Records: $count';
  }

  @override
  String get restoreMerge => 'Merge';

  @override
  String get restoreMergeHint =>
      'Add what\'s missing; where both have a record, keep the more recent one';

  @override
  String get restoreReplace => 'Replace';

  @override
  String get restoreReplaceConfirm =>
      'Everything currently in the app will be replaced by the backup. This can\'t be undone.';

  @override
  String get restoreReplaceConfirmTitle => 'Replace all data?';

  @override
  String get restoreReplaceHint =>
      'Delete the current data and use the backup\'s';

  @override
  String get restoreTitle => 'Restore backup';

  @override
  String get settingsSync => 'Sync';

  @override
  String syncAccount(String login, String server) {
    return '$login on $server';
  }

  @override
  String syncAccountGoogle(String email) {
    return 'Google Drive · $email';
  }

  @override
  String get syncAppPassword => 'App password';

  @override
  String get syncAppPasswordHint =>
      'Create one in Nextcloud → Settings → Security';

  @override
  String get syncCameraDenied =>
      'RustyBucket needs camera access to scan the code. You can paste the code instead.';

  @override
  String get syncClockWarning =>
      'Another device\'s clock is more than a day ahead. Check the date and time on your devices.';

  @override
  String get syncCodeCopied => 'Code copied';

  @override
  String get syncConnect => 'Connect Nextcloud';

  @override
  String get syncConnectAction => 'Connect';

  @override
  String get syncConnectGoogle => 'Connect Google Drive';

  @override
  String get syncConnectGoogleHint =>
      'In a hidden app folder, apart from your files';

  @override
  String get syncConnectHint => 'Start syncing this device\'s data';

  @override
  String get syncCopyCode => 'Copy code';

  @override
  String get syncDeviceName => 'Name of this device';

  @override
  String syncDeviceRemoved(String name) {
    return '$name was removed from sync';
  }

  @override
  String get syncDevices => 'Devices';

  @override
  String get syncDisconnect => 'Disconnect';

  @override
  String get syncDisconnectConfirm =>
      'Stop syncing on this device and sign out? Your data stays on this device and on your other devices.';

  @override
  String syncErasedOn(String date) {
    return 'Erased $date';
  }

  @override
  String get syncEraseWaiting =>
      'Waiting to erase: happens the next time it\'s unlocked and online';

  @override
  String get syncEraseWaitingNextcloud =>
      'Waiting to erase: happens the next time it\'s unlocked and online. Revoke its app password after that.';

  @override
  String get syncGoogleBrowserDone =>
      'Signed in. You can close this tab and go back to RustyBucket.';

  @override
  String get syncGoogleIntro =>
      'RustyBucket can only see its own hidden folder in your Google Drive, not your files. What it stores there is encrypted and counts against your Google storage.';

  @override
  String get syncGoogleSignInAgain => 'Sign in to Google again';

  @override
  String get syncIntro =>
      'Your data is encrypted on this device before it is uploaded. Nextcloud, RustyLocker or Google Drive only store files they can\'t read.';

  @override
  String get syncJoinAction => 'Join';

  @override
  String get syncJoined => 'Joined. This device now syncs.';

  @override
  String get syncJoinWithCode => 'Join with a code';

  @override
  String get syncJoinWithCodeHint =>
      'Another device already syncs: scan or paste its code';

  @override
  String get syncLogin => 'Login';

  @override
  String get syncNeverSynced => 'Not synced yet';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncPairDevice => 'Pair a device';

  @override
  String get syncPairDeviceHint => 'Show the code another device scans to join';

  @override
  String get syncPairingCode => 'Pairing code';

  @override
  String get syncPairSteps =>
      'On the other device: install RustyBucket, open Settings → Sync → Join with a code, and scan this code or paste it.';

  @override
  String get syncPairWarning =>
      'This code gives full access to your financial data. Only show it to your own devices.';

  @override
  String get syncPasteCodeHint => 'Paste the code shown on your other device';

  @override
  String get syncRemove => 'Remove';

  @override
  String get syncRemovedDevices => 'Removed devices';

  @override
  String get syncRemoveDevice => 'Remove from sync';

  @override
  String syncRemoveDeviceConfirm(String name) {
    return '$name won\'t receive anything synced from now on. What it already has stays on it.\n\nFirst revoke its app password in Nextcloud → Settings → Security (\"RustyBucket ($name)\"), so it can\'t reach the server any more.';
  }

  @override
  String syncRemoveDeviceConfirmGoogle(String name) {
    return '$name won\'t receive anything synced from now on. What it already has stays on it.\n\nIt can still reach the encrypted files on Google Drive, but can\'t read anything written after the removal.';
  }

  @override
  String syncRemoveDeviceEraseConfirm(String name) {
    return '$name won\'t receive anything synced from now on, and it erases everything RustyBucket keeps on it the next time it\'s unlocked and online. Anything it hasn\'t synced yet is lost; what it synced stays in the group.\n\nDon\'t revoke its app password in Nextcloud until it shows as erased here: it must reach the server to learn about the erase.';
  }

  @override
  String syncRemoveDeviceEraseConfirmGoogle(String name) {
    return '$name won\'t receive anything synced from now on, and it erases everything RustyBucket keeps on it the next time it\'s unlocked and online. Anything it hasn\'t synced yet is lost; what it synced stays in the group.';
  }

  @override
  String syncRemoveDeviceTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get syncRemoveEraseOption => 'Also erase its RustyBucket data';

  @override
  String get syncRunning => 'Syncing…';

  @override
  String get syncScanCode => 'Scan QR code';

  @override
  String get syncServerUrl => 'Server address';

  @override
  String get syncServerUrlHint => 'e.g. cloud.example.com';

  @override
  String get syncSignInBrowser => 'Sign in with the browser';

  @override
  String get syncSignInGoogle => 'Sign in with Google';

  @override
  String syncSignInToJoin(String server) {
    return 'Sign in to $server to join';
  }

  @override
  String syncSignInToJoinGoogle(String email) {
    return 'Sign in to Google as $email to join';
  }

  @override
  String get syncStarted => 'Sync is on. Pair your other devices with a code.';

  @override
  String get syncStartNew => 'Start sync with this device\'s data';

  @override
  String get syncStartNewHint => 'Your other devices then join with a code';

  @override
  String get syncThisDevice => 'This device';

  @override
  String syncTileLastSync(String time) {
    return 'Last synced $time';
  }

  @override
  String get syncUseAppPassword => 'Use an app password instead';

  @override
  String get syncWaitingForBrowser =>
      'Finish signing in in the browser, then come back here.';

  @override
  String get syncTileNotSetUp =>
      'Keep your devices in step through Nextcloud or Google Drive';

  @override
  String get createBackup => 'Create backup';

  @override
  String get createBackupHint =>
      'An encrypted file protected by its own password';

  @override
  String get restoreFromBackup => 'Restore from backup';

  @override
  String get restoreFromBackupHint => 'Merge with or replace the current data';

  @override
  String get settingsBackup => 'Backup';

  @override
  String get erasedTitle => 'Data erased';

  @override
  String erasedBody(String name) {
    return 'This device was removed from sync by $name and its RustyBucket data was erased.';
  }

  @override
  String get erasedBodyUnknown =>
      'This device was removed from sync by another device and its RustyBucket data was erased.';

  @override
  String get invalidNotABackup =>
      'This file isn\'t a RustyBucket backup or is damaged';

  @override
  String get errSyncOffline =>
      'Can\'t reach the server. Check your connection.';

  @override
  String get errSyncUnauthorized =>
      'Nextcloud rejected the login. Disconnect and sign in again.';

  @override
  String get errSyncServerFull => 'Your sync storage is full.';

  @override
  String get errSyncServer => 'The server reported an error. Try again later.';

  @override
  String get errSyncProtocol =>
      'The server answered unexpectedly. Is this a Nextcloud server?';

  @override
  String get errSyncCertificateExpired =>
      'The server\'s certificate has expired. Renew it on the server; RustyBucket won\'t connect until then.';

  @override
  String get errSyncCertificateUntrusted =>
      'The server\'s certificate isn\'t trusted. RustyBucket only connects to servers with a valid certificate.';

  @override
  String get errSyncInsecure => 'Use an https:// address.';

  @override
  String get errSyncWrongKey =>
      'The code doesn\'t match the sync data on the server.';

  @override
  String get errSyncGroupMissing =>
      'This sync wasn\'t found on the server. Was it deleted, or are you signed in to another account?';

  @override
  String get errSyncCorrupt => 'Sync data on the server is damaged.';

  @override
  String get errSyncUpdateRequired =>
      'Another device uses a newer RustyBucket. Update the app to keep syncing.';

  @override
  String get errSyncMissingData =>
      'Some sync data is missing on the server. Try again later.';

  @override
  String get errSyncInvalidCode => 'That\'s not a RustyBucket pairing code.';

  @override
  String get errSyncWrongServer =>
      'This code belongs to another Nextcloud server. Disconnect first.';

  @override
  String get errSyncNotConfigured => 'Sync isn\'t set up on this device.';

  @override
  String get errSyncNotFound => 'Not found on the server. Check the address.';

  @override
  String get errSyncRemoved =>
      'This device was removed from sync on another device. Disconnect; to sync again, join with a new code.';

  @override
  String get errSyncRotationUntrusted =>
      'A key change on the server couldn\'t be verified, so sync stopped to protect your data.';

  @override
  String get errSyncGoogleSignIn => 'Google needs you to sign in again.';

  @override
  String get errSyncWrongAccount =>
      'This code belongs to another Google account. Disconnect first.';

  @override
  String get errSyncWrongStorage =>
      'This code is for another kind of storage (Nextcloud or Google Drive). Disconnect first.';

  @override
  String get errSyncCancelled => 'Sign-in cancelled.';

  @override
  String get errSyncErased =>
      'This device was removed from sync and its data erased.';

  @override
  String get syncJoinExisting => 'Join existing sync';

  @override
  String get fuelUnit => 'Fuel unit';

  @override
  String get unitLitre => 'l';

  @override
  String get unitGallon => 'gal';

  @override
  String get unitKwh => 'kWh';

  @override
  String consumptionPer100(String value, String fuel, String distance) {
    return '$value $fuel/100 $distance';
  }

  @override
  String consumptionMpg(String value) {
    return '$value mpg';
  }

  @override
  String consumptionPerUnit(String value, String distance, String fuel) {
    return '$value $distance/$fuel';
  }

  @override
  String get recordKindFuel => 'Fuel';

  @override
  String get recordKindExpense => 'Expense';

  @override
  String get categoryInsurance => 'Insurance';

  @override
  String get categoryTax => 'Tax';

  @override
  String get categoryParking => 'Parking';

  @override
  String get categoryWash => 'Wash';

  @override
  String get categoryParts => 'Parts';

  @override
  String get categoryTolls => 'Tolls';

  @override
  String get categoryFines => 'Fines';

  @override
  String get categoryOther => 'Other';

  @override
  String get addFuel => 'Fill-up';

  @override
  String get addExpense => 'Expense';

  @override
  String odometerOptional(String unit) {
    return 'Odometer ($unit, optional)';
  }

  @override
  String fuelQuantity(String unit) {
    return 'Amount ($unit)';
  }

  @override
  String get invalidFuelQuantityRequired => 'Enter the amount filled';

  @override
  String get fuelFull => 'Full tank';

  @override
  String get fuelFullHint =>
      'Filled to the top: consumption is measured between full tanks';

  @override
  String get fuelMissed => 'Missed earlier fill-ups';

  @override
  String get fuelMissedHint => 'Some fill-ups before this one weren\'t entered';

  @override
  String get expenseCategory => 'Category';

  @override
  String get invalidCostRequired => 'Enter the amount';

  @override
  String pricePerUnit(String price, String unit) {
    return '$price per $unit';
  }

  @override
  String get invalidFuelUnitInUse =>
      'The fuel unit can\'t change once there are fill-ups';

  @override
  String get fuelPartial => 'partial';

  @override
  String get sectionFuel => 'Fuel';

  @override
  String get sectionCosts => 'Costs';

  @override
  String fuelAverageOver(String distance, String unit) {
    return 'Average over $distance $unit';
  }

  @override
  String get fuelNeedsTwoFull => 'Consumption needs two full-tank fill-ups';

  @override
  String fuelLastSpan(String from, String to) {
    return 'Last: $from – $to';
  }

  @override
  String fuelBought(String quantity, String unit, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fill-ups',
      one: '1 fill-up',
    );
    return '$quantity $unit in $_temp0';
  }

  @override
  String pricePerUnitAverage(String price, String unit) {
    return 'average $price per $unit';
  }

  @override
  String get costsLast12Months => 'Last 12 months';

  @override
  String get costsAllTime => 'All time';

  @override
  String costPer100(String amount, String unit) {
    return '$amount per 100 $unit';
  }

  @override
  String fuelCostPer100(String amount, String unit) {
    return 'Fuel: $amount per 100 $unit';
  }

  @override
  String get exportCsv => 'Export to CSV';

  @override
  String get exportCsvHint => 'Records as a spreadsheet file';

  @override
  String get vehicle => 'Vehicle';

  @override
  String get allVehicles => 'All vehicles';

  @override
  String get exportFrom => 'From';

  @override
  String get exportTo => 'To';

  @override
  String get exportAnyDate => 'Any';

  @override
  String get exportKinds => 'Records';

  @override
  String get exportHint =>
      'One row per record, all kinds in one file. Amounts in each vehicle\'s currency, distances in its unit.';

  @override
  String get exportSave => 'Export';

  @override
  String exportDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported $count records',
      one: 'Exported 1 record',
      zero: 'Exported, no records matched',
    );
    return '$_temp0';
  }

  @override
  String get recordKindRepair => 'Repair';

  @override
  String get addRepair => 'Repair or upgrade';

  @override
  String get repairTitle => 'What was done';

  @override
  String get repairTitleHintRepair => 'e.g. Replaced alternator';

  @override
  String get repairTitleHintUpgrade => 'e.g. Fitted dashcam';

  @override
  String get invalidRepairTitleRequired => 'Say what was done';

  @override
  String get repairWorkRepair => 'Repair';

  @override
  String get repairWorkUpgrade => 'Upgrade';

  @override
  String get costsRepairs => 'Repairs';

  @override
  String get costsUpgrades => 'Upgrades';

  @override
  String get odometerEstimated =>
      'Leave empty if unknown: the estimate is used';

  @override
  String get syncConnectLocker => 'Connect RustyLocker';

  @override
  String get syncConnectLockerHint => 'Your own sync server';

  @override
  String get syncLockerIntro =>
      'Sign in with your RustyLocker account. The password is used once: the server gives this device its own access, which you can revoke in RustyLocker\'s web page under Devices.';

  @override
  String get syncLockerServerHint => 'e.g. locker.example.com:8443';

  @override
  String get syncPassword => 'Password';

  @override
  String get syncLiveSynced => 'Synced changes from another device';

  @override
  String get errSyncLockerUnauthorized =>
      'RustyLocker rejected the login. Check the username and password, or disconnect and sign in again.';

  @override
  String get errSyncLockerProtocol =>
      'The server answered unexpectedly. Is this a RustyLocker server?';

  @override
  String syncRemoveDeviceConfirmLocker(String name) {
    return '$name won\'t receive anything synced from now on. What it already has stays on it.\n\nFirst revoke it in RustyLocker\'s web page under Devices (\"RustyBucket on $name\"), so it can\'t reach the server any more.';
  }

  @override
  String syncRemoveDeviceEraseConfirmLocker(String name) {
    return '$name won\'t receive anything synced from now on, and it erases everything RustyBucket keeps on it the next time it\'s unlocked and online. Anything it hasn\'t synced yet is lost; what it synced stays in the group.\n\nDon\'t revoke it in RustyLocker until it shows as erased here: it must reach the server to learn about the erase.';
  }
}
