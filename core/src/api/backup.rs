use std::path::Path;

use super::vault::{with_db, with_vault};
pub use crate::backup::{BackupInfo, RestoreMode, RestoreSummary};
use crate::backup;
use crate::crypto::KdfParams;
use crate::error::CoreResult;

/// Writes an encrypted backup to `out_path`; `work_dir` is for temporary
/// (encrypted) files.
pub fn backup_export(password: String, out_path: String, work_dir: String) -> CoreResult<BackupInfo> {
    with_db(|c| backup::export(c, &password, Path::new(&out_path), Path::new(&work_dir), KdfParams::DEFAULT))
}

/// Verifies the password and summarizes a backup without changing anything.
pub fn backup_inspect(path: String, password: String, work_dir: String) -> CoreResult<BackupInfo> {
    backup::inspect(Path::new(&path), &password, Path::new(&work_dir))
}

pub fn backup_restore(path: String, password: String, work_dir: String, mode: RestoreMode) -> CoreResult<RestoreSummary> {
    with_vault(|v| backup::restore(v.conn_mut(), Path::new(&path), &password, Path::new(&work_dir), mode))
}
