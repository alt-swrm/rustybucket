//! Vault lifecycle for the UI. One vault is unlocked at a time; the session is
//! process-global so every other API call can reach the open database.

use std::path::Path;
use std::sync::{Mutex, MutexGuard};

use crate::crypto::SecretKey;
use crate::error::{CoreError, CoreResult};
pub use crate::vault::{ErasedNotice, SecretKind, VaultStatus};
use crate::vault::{Credential, Vault};

static SESSION: Mutex<Option<Vault>> = Mutex::new(None);

/// Housekeeping after an unlock: on a device that doesn't sync, rows deleted
/// more than 90 days ago go for good. Best effort: it must never keep the
/// user out.
fn opened(mut vault: Vault) -> Vault {
    let _ = crate::sync::retention::purge_unsynced(vault.conn_mut(), crate::clock::now_ms());
    vault
}

fn session() -> MutexGuard<'static, Option<Vault>> {
    // A panic while holding the lock leaves no partial state worth refusing over.
    SESSION.lock().unwrap_or_else(|e| e.into_inner())
}

/// Runs `f` against the unlocked vault, or fails with [`CoreError::VaultLocked`].
pub(crate) fn with_vault<T>(f: impl FnOnce(&mut Vault) -> CoreResult<T>) -> CoreResult<T> {
    session().as_mut().map_or(Err(CoreError::VaultLocked), f)
}

/// Like [`with_vault`], for callers with their own error type (the sync engine).
pub(crate) fn with_vault_as<T, E: From<CoreError>>(f: impl FnOnce(&mut Vault) -> Result<T, E>) -> Result<T, E> {
    match session().as_mut() {
        Some(v) => f(v),
        None => Err(CoreError::VaultLocked.into()),
    }
}

/// Read-only access to the open database.
pub(crate) fn with_db<T>(f: impl FnOnce(&rusqlite::Connection) -> CoreResult<T>) -> CoreResult<T> {
    with_vault(|v| f(v.conn()))
}

/// Runs `f` in a database transaction: committed on `Ok`, rolled back on `Err`.
pub(crate) fn with_tx<T>(f: impl FnOnce(&rusqlite::Transaction) -> CoreResult<T>) -> CoreResult<T> {
    with_vault(|v| {
        let tx = v.conn_mut().transaction()?;
        let out = f(&tx)?;
        tx.commit()?;
        Ok(out)
    })
}

pub fn vault_status(dir: String) -> CoreResult<VaultStatus> {
    Vault::status(Path::new(&dir)).map(Into::into)
}

/// Erases the open vault: another device removed this one from sync and asked
/// it to erase its data. `by` names that device.
pub(crate) fn erase_open_vault(by: &str) -> CoreResult<()> {
    let vault = session().take().ok_or(CoreError::VaultLocked)?;
    vault.erase(&ErasedNotice { by: by.into(), at: crate::clock::wall_ms() }.into())
}

/// Set when the vault was erased because another device removed this one
/// from sync; shown once, then [`vault_dismiss_erased_notice`].
pub fn vault_erased_notice(dir: String) -> Option<ErasedNotice> {
    Vault::erased_notice(Path::new(&dir)).map(Into::into)
}

pub fn vault_dismiss_erased_notice(dir: String) -> CoreResult<()> {
    Vault::dismiss_erased_notice(Path::new(&dir))
}

/// Creates the vault, leaves it unlocked and returns the recovery code (show once).
pub fn vault_create(dir: String, secret: String, kind: SecretKind) -> CoreResult<String> {
    let (vault, code) = Vault::create(Path::new(&dir), &secret, kind.into())?;
    *session() = Some(vault);
    Ok(code.to_string())
}

pub fn vault_unlock_with_secret(dir: String, secret: String) -> CoreResult<()> {
    let vault = Vault::unlock(Path::new(&dir), Credential::Secret(&secret))?;
    *session() = Some(opened(vault));
    Ok(())
}

/// After a recovery unlock the UI should make the user set a new PIN/password.
pub fn vault_unlock_with_recovery_code(dir: String, code: String) -> CoreResult<()> {
    let vault = Vault::unlock(Path::new(&dir), Credential::RecoveryCode(&code))?;
    *session() = Some(opened(vault));
    Ok(())
}

/// Closes the database and wipes keys from memory.
#[flutter_rust_bridge::frb(sync)]
pub fn vault_lock() {
    *session() = None;
}

#[flutter_rust_bridge::frb(sync)]
pub fn vault_is_unlocked() -> bool {
    session().is_some()
}

pub fn vault_change_secret(new_secret: String, kind: SecretKind) -> CoreResult<()> {
    with_vault(|v| v.change_secret(&new_secret, kind.into()))
}

pub fn vault_regenerate_recovery_code() -> CoreResult<String> {
    with_vault(|v| v.regenerate_recovery_code().map(|c| c.to_string()))
}

/// Creates the biometric slot and returns its 32-byte key. The caller must
/// store it only encrypted by a biometric-bound platform key, then forget it.
pub fn vault_enable_biometric() -> CoreResult<Vec<u8>> {
    with_vault(|v| v.enable_biometric().map(|k| k.expose().to_vec()))
}

pub fn vault_disable_biometric() -> CoreResult<()> {
    with_vault(|v| v.disable_biometric())
}

#[flutter_rust_bridge::frb(sync)]
pub fn vault_biometric_enabled() -> bool {
    session().as_ref().is_some_and(|v| v.biometric_enabled())
}

/// Unlocks with the key released by the platform after a biometric prompt.
pub fn vault_unlock_with_biometric_key(dir: String, key: Vec<u8>) -> CoreResult<()> {
    let key = SecretKey::from_slice(&key).map_err(|_| CoreError::WrongCredentials)?;
    let vault = Vault::unlock(Path::new(&dir), Credential::BiometricKey(&key))?;
    *session() = Some(opened(vault));
    Ok(())
}
