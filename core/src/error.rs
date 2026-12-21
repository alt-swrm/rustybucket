/// Errors crossing the FFI boundary. The UI maps each variant to a localized
/// message, so variants carry codes/context, never user-facing text.
#[derive(Debug, thiserror::Error)]
pub enum CoreError {
    #[error("wrong PIN, password or recovery code")]
    WrongCredentials,
    #[error("too many attempts; retry in {retry_after_secs}s")]
    TooManyAttempts { retry_after_secs: u64 },
    #[error("PIN or password does not meet the minimum requirements")]
    WeakSecret,
    #[error("vault not found")]
    VaultNotFound,
    #[error("vault already exists")]
    VaultAlreadyExists,
    #[error("vault is locked")]
    VaultLocked,
    #[error("key file is corrupted or unsupported")]
    CorruptKeyFile,
    #[error("wrong key or corrupted database")]
    WrongKeyOrCorrupt,
    #[error("database schema v{found} is newer than supported v{supported}")]
    SchemaTooNew { found: u32, supported: u32 },
    #[error("not found")]
    NotFound,
    #[error("invalid input: {0:?}")]
    Invalid(InvalidReason),
    #[error("storage error: {0}")]
    Storage(String),
    #[error("I/O error: {0}")]
    Io(String),
    /// Sync failed; `code` is a stable error code (see `SyncError::code`).
    #[error("sync error: {code}")]
    Sync { code: String },
}

impl From<rusqlite::Error> for CoreError {
    fn from(e: rusqlite::Error) -> Self {
        match e.sqlite_error_code() {
            Some(rusqlite::ErrorCode::NotADatabase) => CoreError::WrongKeyOrCorrupt,
            _ => CoreError::Storage(e.to_string()),
        }
    }
}

impl From<rustykit::KitError> for CoreError {
    fn from(e: rustykit::KitError) -> Self {
        use rustykit::KitError as K;
        match e {
            K::WrongCredentials => CoreError::WrongCredentials,
            K::TooManyAttempts { retry_after_secs } => CoreError::TooManyAttempts { retry_after_secs },
            K::WeakSecret => CoreError::WeakSecret,
            K::VaultNotFound => CoreError::VaultNotFound,
            K::VaultAlreadyExists => CoreError::VaultAlreadyExists,
            K::CorruptKeyFile => CoreError::CorruptKeyFile,
            K::Io(s) => CoreError::Io(s),
        }
    }
}

impl From<std::io::Error> for CoreError {
    fn from(e: std::io::Error) -> Self {
        CoreError::Io(e.to_string())
    }
}

/// Why an input was rejected; the UI shows a localized message per variant.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum InvalidReason {
    InvalidId,
    EmptyName,
    DuplicateName,
    /// A setting value outside its allowed range.
    OutOfRange,
    /// Dates are `YYYY-MM-DD`.
    InvalidDate,
    /// Currency codes are three letters (ISO 4217).
    InvalidCurrencyCode,
    /// A maintenance type needs a distance or a time interval (or both).
    IntervalRequired,
    /// A maintenance record must cover at least one maintenance type.
    MaintenanceTypeRequired,
    /// Still referenced, e.g. a maintenance type that records use.
    InUse,
    /// A record refers to a maintenance type or tracked item of another vehicle.
    WrongVehicle,
    /// Not a RustyBucket backup, or a damaged one.
    NotABackup,
    /// A tracking record must name the item installed or removed.
    TrackedItemRequired,
    /// Every record but an expense needs an odometer reading.
    OdometerRequired,
    /// Expenses need an amount.
    CostRequired,
    /// A fuel record needs a quantity above zero.
    FuelQuantityRequired,
    /// The vehicle has fill-ups in its current fuel unit.
    FuelUnitInUse,
    /// A repair record needs a title (what was done).
    RepairTitleRequired,
}

impl From<InvalidReason> for CoreError {
    fn from(r: InvalidReason) -> Self {
        CoreError::Invalid(r)
    }
}

pub type CoreResult<T> = Result<T, CoreError>;
