//! Sync between devices through a dumb, untrusted file store. The engine and
//! the protocol come from RustyCoin; the building blocks are shared through
//! rustykit. See docs/DESIGN.md, phase 4.

pub mod engine;
pub mod identity;
pub mod merge;
pub mod retention;

pub use rustykit::sync::{envelope, gdrive, locker, pairing, remote, rotation, webdav};

use crate::error::CoreError;

/// Tables that belong to this device: its sync credentials, keys and
/// cursors. Dropped from backup and snapshot copies.
pub(crate) const LOCAL_TABLES: &[&str] = &["sync_state", "sync_cursor", "sync_epoch", "sync_member"];
use remote::RemoteError;

#[derive(Debug, thiserror::Error)]
pub enum SyncError {
    #[error(transparent)]
    Core(#[from] CoreError),
    #[error(transparent)]
    Remote(#[from] RemoteError),
    #[error("sync is not set up")]
    NotConfigured,
    /// The sync key doesn't match the group (wrong code, or the key was rotated).
    #[error("wrong sync key")]
    WrongKey,
    /// The group folder is gone from the server.
    #[error("sync group not found on the server")]
    GroupMissing,
    #[error("remote data is damaged")]
    Corrupt,
    /// Another device runs a newer app version.
    #[error("remote data needs a newer app version")]
    UpdateRequired,
    /// Batches needed to catch up were removed and no snapshot covers them.
    #[error("data needed to catch up is missing")]
    MissingData,
    #[error("not a pairing code")]
    InvalidCode,
    /// Another device removed this one from the group.
    #[error("this device was removed from the sync group")]
    Removed,
    /// Another device removed this one and asked it to erase its data; `by`
    /// names that device. The caller erases the vault.
    #[error("this device was removed from the sync group and must erase its data")]
    Erase { by: String },
    /// A key rotation on the server isn't signed by a known group member.
    #[error("a key rotation could not be verified")]
    RotationUntrusted,
    /// A file encrypted under a key epoch this device doesn't have.
    #[error("file from an unknown key epoch")]
    UnknownEpoch,
}

impl From<rustykit::sync::ProtoError> for SyncError {
    fn from(e: rustykit::sync::ProtoError) -> Self {
        use rustykit::sync::ProtoError as P;
        match e {
            P::WrongKey => SyncError::WrongKey,
            P::Corrupt => SyncError::Corrupt,
            P::UpdateRequired => SyncError::UpdateRequired,
            P::InvalidCode => SyncError::InvalidCode,
            P::RotationUntrusted => SyncError::RotationUntrusted,
            P::UnknownEpoch => SyncError::UnknownEpoch,
        }
    }
}

impl From<rustykit::KitError> for SyncError {
    fn from(e: rustykit::KitError) -> Self {
        SyncError::Core(e.into())
    }
}

impl From<rusqlite::Error> for SyncError {
    fn from(e: rusqlite::Error) -> Self {
        SyncError::Core(e.into())
    }
}

impl From<std::io::Error> for SyncError {
    fn from(e: std::io::Error) -> Self {
        SyncError::Core(e.into())
    }
}

impl SyncError {
    /// Stable code stored as the last sync error and mapped to a message by the UI.
    pub fn code(&self) -> &'static str {
        match self {
            SyncError::Core(_) => "local",
            SyncError::Remote(RemoteError::Offline) => "offline",
            SyncError::Remote(RemoteError::Unauthorized) => "unauthorized",
            SyncError::Remote(RemoteError::NotFound) => "not_found",
            SyncError::Remote(RemoteError::InsufficientStorage) => "server_full",
            SyncError::Remote(RemoteError::Server(_)) => "server",
            SyncError::Remote(RemoteError::Protocol(_)) => "protocol",
            SyncError::Remote(RemoteError::CertificateExpired) => "certificate_expired",
            SyncError::Remote(RemoteError::CertificateUntrusted) => "certificate_untrusted",
            SyncError::Remote(RemoteError::Insecure) => "insecure",
            SyncError::Remote(RemoteError::TokenExpired) => "token_expired",
            SyncError::Remote(RemoteError::Cancelled) => "cancelled",
            SyncError::NotConfigured => "not_configured",
            SyncError::WrongKey => "wrong_key",
            SyncError::GroupMissing => "group_missing",
            SyncError::Corrupt => "corrupt",
            SyncError::UpdateRequired => "update_required",
            SyncError::MissingData => "missing_data",
            SyncError::InvalidCode => "invalid_code",
            SyncError::Removed => "removed",
            SyncError::Erase { .. } => "erased",
            SyncError::RotationUntrusted => "rotation_untrusted",
            SyncError::UnknownEpoch => "wrong_key",
        }
    }
}

impl From<SyncError> for CoreError {
    fn from(e: SyncError) -> Self {
        match e {
            SyncError::Core(e) => e,
            other => CoreError::Sync { code: other.code().into() },
        }
    }
}
