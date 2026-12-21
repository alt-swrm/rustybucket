//! RustyBucket core: business logic and encrypted storage for the car
//! maintenance tracker. See docs/DESIGN.md for the architecture.

pub mod api;
pub mod backup;
pub mod clock;
pub use rustykit::crypto;
pub mod domain;
pub mod error;
mod frb_generated;
pub mod profile;
pub mod storage;
pub mod sync;
pub mod vault;
