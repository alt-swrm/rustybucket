//! The FFI surface Flutter calls through flutter_rust_bridge. Thin wrappers:
//! the rules live in `domain`, `vault` and `storage`.

pub mod backup;
pub mod maintenance;
pub mod record;
pub mod report;
pub mod settings;
pub mod sync;
pub mod system;
pub mod tracking;
pub mod vault;
pub mod vehicle;
