//! RustyBucket core: business logic and encrypted storage for the car
//! maintenance tracker. See docs/DESIGN.md for the architecture.

pub mod api;
pub mod clock;
pub mod crypto;
pub mod domain;
pub mod error;
mod frb_generated;
pub mod storage;
pub mod vault;
