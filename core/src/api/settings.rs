use super::vault::{with_db, with_tx};
use crate::domain::settings;
use crate::error::CoreResult;

pub fn get_auto_lock_secs() -> CoreResult<u32> {
    with_db(settings::auto_lock_secs)
}

pub fn set_auto_lock_secs(secs: u32) -> CoreResult<()> {
    with_tx(|tx| settings::set_auto_lock_secs(tx, secs))
}
