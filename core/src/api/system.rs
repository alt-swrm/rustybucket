use crate::crypto::SecretKey;
use crate::error::CoreResult;
use crate::storage;

pub struct CoreInfo {
    pub core_version: String,
    pub sqlcipher_version: String,
    pub schema_version: u32,
    /// Short git commit the core was built from; empty outside a git checkout.
    pub commit: String,
}

/// Build/runtime info; also a smoke test that SQLCipher is linked and the schema applies.
pub fn core_info() -> CoreResult<CoreInfo> {
    let conn = storage::open_in_memory(&SecretKey::generate())?;
    Ok(CoreInfo {
        core_version: env!("CARGO_PKG_VERSION").to_string(),
        sqlcipher_version: storage::cipher_version(&conn)?,
        schema_version: storage::SCHEMA_VERSION,
        commit: env!("RB_COMMIT").to_string(),
    })
}

#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    crate::profile::set();
    flutter_rust_bridge::setup_log_to_console(log::LevelFilter::Warn);
    flutter_rust_bridge::setup_backtrace();
}
