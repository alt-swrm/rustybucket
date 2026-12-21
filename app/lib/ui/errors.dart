import '../l10n/gen/app_localizations.dart';
import '../src/rust/error.dart';

/// Localized message for any error thrown by the Rust core.
String describeError(AppLocalizations l, Object error) {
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
};
