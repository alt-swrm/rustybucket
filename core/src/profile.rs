//! RustyBucket's identity for the shared core (rustykit). The labels are
//! part of key derivation and file headers: changing any of them would make
//! existing vaults and synced data unreadable.

use rustykit::profile::{self, Profile};

pub static PROFILE: Profile = Profile {
    name: "RustyBucket",
    version: env!("CARGO_PKG_VERSION"),
    label: "rustybucket",
    magic: *b"RB",
    google_client: profile::google_client(option_env!("RB_GOOGLE_CLIENT_ID"), option_env!("RB_GOOGLE_CLIENT_SECRET")),
};

/// Idempotent; called at startup and whenever a database is opened, so
/// tests get it too.
pub fn set() {
    profile::set(&PROFILE);
}
