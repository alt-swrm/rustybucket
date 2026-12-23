import '../l10n/gen/app_localizations.dart';
import '../src/rust/error.dart';

/// Localized message for any error thrown by the Rust core. [google] or
/// [locker]: the error came from Google Drive or RustyLocker sync (some codes
/// read differently there).
String describeError(
  AppLocalizations l,
  Object error, {
  bool google = false,
  bool locker = false,
}) {
  if (error is! CoreError) return l.errUnexpected(error.toString());
  return switch (error) {
    CoreError_WrongCredentials() => l.errWrongCredentials,
    CoreError_TooManyAttempts(:final retryAfterSecs) => l.errTooManyAttempts(
      retryAfterSecs.toInt(),
    ),
    CoreError_WeakSecret() => l.errWeakSecret,
    CoreError_VaultLocked() => l.errVaultLocked,
    CoreError_CorruptKeyFile() || CoreError_WrongKeyOrCorrupt() => l.errCorrupt,
    CoreError_SchemaTooNew() => l.errSchemaTooNew,
    CoreError_NotFound() => l.errNotFound,
    CoreError_Invalid(:final field0) => describeInvalid(l, field0),
    CoreError_Sync(:final code) => describeSyncError(
      l,
      code,
      google: google,
      locker: locker,
    ),
    CoreError_VaultNotFound() ||
    CoreError_VaultAlreadyExists() ||
    CoreError_Storage() ||
    CoreError_Io() => l.errUnexpected(error.toString()),
  };
}

String describeInvalid(AppLocalizations l, InvalidReason r) => switch (r) {
  InvalidReason.invalidId => l.errNotFound,
  InvalidReason.emptyName => l.invalidEmptyName,
  InvalidReason.duplicateName => l.invalidDuplicateName,
  InvalidReason.outOfRange => l.invalidOutOfRange,
  InvalidReason.invalidDate => l.invalidDate,
  InvalidReason.invalidCurrencyCode => l.invalidCurrencyCode,
  InvalidReason.intervalRequired => l.invalidIntervalRequired,
  InvalidReason.maintenanceTypeRequired => l.invalidMaintenanceTypeRequired,
  InvalidReason.wrongVehicle => l.invalidWrongVehicle,
  InvalidReason.inUse => l.invalidInUse,
  InvalidReason.trackedItemRequired => l.invalidTrackedItemRequired,
  InvalidReason.notABackup => l.invalidNotABackup,
  InvalidReason.odometerRequired => l.odometerRequired,
  InvalidReason.costRequired => l.invalidCostRequired,
  InvalidReason.fuelQuantityRequired => l.invalidFuelQuantityRequired,
  InvalidReason.fuelUnitInUse => l.invalidFuelUnitInUse,
  InvalidReason.repairTitleRequired => l.invalidRepairTitleRequired,
};

/// Message for a sync error code (`SyncError::code` in the core).
String describeSyncError(
  AppLocalizations l,
  String code, {
  bool google = false,
  bool locker = false,
}) => switch (code) {
  'offline' => l.errSyncOffline,
  'unauthorized' ||
  'token_expired' ||
  'google_sign_in' when google => l.errSyncGoogleSignIn,
  'protocol' when google => l.errSyncServer,
  'unauthorized' when locker => l.errSyncLockerUnauthorized,
  'protocol' when locker => l.errSyncLockerProtocol,
  'unauthorized' => l.errSyncUnauthorized,
  'not_found' => l.errSyncNotFound,
  'server_full' => l.errSyncServerFull,
  'server' => l.errSyncServer,
  'protocol' => l.errSyncProtocol,
  'certificate_expired' => l.errSyncCertificateExpired,
  'certificate_untrusted' => l.errSyncCertificateUntrusted,
  'insecure' => l.errSyncInsecure,
  'not_configured' => l.errSyncNotConfigured,
  'wrong_key' => l.errSyncWrongKey,
  'group_missing' => l.errSyncGroupMissing,
  'corrupt' => l.errSyncCorrupt,
  'update_required' => l.errSyncUpdateRequired,
  'missing_data' => l.errSyncMissingData,
  'invalid_code' => l.errSyncInvalidCode,
  'wrong_server' => l.errSyncWrongServer,
  'removed' => l.errSyncRemoved,
  'erased' => l.errSyncErased,
  'rotation_untrusted' => l.errSyncRotationUntrusted,
  'wrong_account' => l.errSyncWrongAccount,
  'wrong_storage' => l.errSyncWrongStorage,
  'token_expired' || 'google_sign_in' => l.errSyncGoogleSignIn,
  'cancelled' => l.errSyncCancelled,
  _ => l.errUnexpected(code),
};
