//! The sync cycle (ported from RustyCoin): list the remote, download what's new, apply it
//! (newer wins), push local changes, then compact. Network I/O happens outside
//! the database lock; each database step is one short transaction.
//!
//! Remote layout under `<folder>/<sync_id hex>/`:
//! ```text
//! meta.json                              format, sync id, key epoch, key check (plaintext)
//! devices/<device>.rbd                   name, platform, last sync, public keys
//! batches/<device>/<seq:010>.rbb         change batches, seq 1, 2, 3 … per device
//! snapshots/<created:020>-<device>.rbs   full state; .rbc next to it holds its metadata
//! ```

use std::collections::{BTreeMap, HashMap};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::Mutex;

use base64::Engine as _;
use base64::engine::general_purpose::URL_SAFE_NO_PAD as B64;
use rusqlite::types::{Value, ValueRef};
use rusqlite::{Connection, OptionalExtension, params};
use serde::{Deserialize, Serialize};
use uuid::Uuid;
use zeroize::Zeroizing;

use crate::crypto::{self, SecretKey};
use crate::error::{CoreError, CoreResult};
use crate::storage::{self, ScratchDb};

use super::envelope::{GroupKeys, Keyring, Kind};
use super::rotation::{self, Erased, Rotation};
use super::merge::{self, CHILDREN, MergeOutcome, TABLES};
use super::remote::{RemoteEntry, RemoteError, RemoteStore};
use super::{SyncError, identity, retention};
use rustykit::hlc;

const META_FORMAT: u32 = 1;
const DAY_MS: i64 = 86_400_000;
/// Upper bound for a decompressed batch.
const MAX_BATCH_BYTES: usize = 256 << 20;

/// Synced tables and their key column. Settings stay on each device.
fn synced_tables() -> impl Iterator<Item = (&'static str, &'static str)> {
    TABLES.iter().copied()
}

/// Synced tables plus the child rows that travel with records.
fn staged_tables() -> impl Iterator<Item = &'static str> {
    TABLES.iter().chain(CHILDREN).map(|(t, _)| *t)
}

/// Retention and compaction thresholds.
#[derive(Debug, Clone)]
pub struct Limits {
    /// Tombstones older than this are purged; a device that hasn't synced for
    /// this long rejoins.
    pub tombstone_retention_ms: i64,
    /// Batches stay this long after a snapshot covers them.
    pub batch_retention_ms: i64,
    /// At most one compaction snapshot per this interval (group-wide).
    pub snapshot_interval_ms: i64,
    /// Write a snapshot when batches not covered by the newest one exceed either.
    pub compact_files: usize,
    pub compact_bytes: u64,
    /// Remote versions further ahead of the local wall clock trigger a warning.
    pub clock_warning_ms: i64,
    /// A sync refreshes the "last sync" in this device's file at most this often.
    /// On a store with a change feed every upload wakes the other devices: if
    /// their syncs always uploaded something, two open apps would never stop.
    pub device_file_interval_ms: i64,
}

impl Default for Limits {
    fn default() -> Self {
        Self {
            tombstone_retention_ms: retention::TOMBSTONE_RETENTION_MS,
            batch_retention_ms: 30 * DAY_MS,
            snapshot_interval_ms: DAY_MS,
            compact_files: 500,
            compact_bytes: 5 << 20,
            clock_warning_ms: DAY_MS,
            // Below the apps' 15-minute timer, so each of its syncs shows up.
            device_file_interval_ms: 10 * 60_000,
        }
    }
}

/// Access to the open database. The engine locks it only for short steps.
pub trait Database {
    fn with<T, E: From<CoreError>>(&self, f: impl FnOnce(&mut Connection) -> Result<T, E>) -> Result<T, E>;
}

impl Database for Mutex<Connection> {
    fn with<T, E: From<CoreError>>(&self, f: impl FnOnce(&mut Connection) -> Result<T, E>) -> Result<T, E> {
        f(&mut self.lock().unwrap_or_else(|e| e.into_inner()))
    }
}

#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct SyncReport {
    /// Rows taken from other devices.
    pub pulled: usize,
    /// Rows sent to other devices.
    pub pushed: usize,
    pub snapshot_applied: bool,
    pub snapshot_published: bool,
    /// This device removed others and rotated the group key.
    pub rotated: bool,
    /// How far (ms) the newest remote change is ahead of this device's clock,
    /// when that exceeds [`Limits::clock_warning_ms`]; otherwise 0.
    pub clock_ahead_ms: i64,
}

/// Another device of the group, from its `devices/` file.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct DeviceInfo {
    pub id: String,
    pub name: String,
    pub platform: String,
    pub app_version: String,
    pub last_sync: i64,
    pub box_public: String,
    pub sign_public: String,
}

#[derive(Serialize, Deserialize)]
struct Meta {
    format: u32,
    sync_id: String,
    epoch: u32,
    key_check: String,
}

/// Snapshot metadata, inside the snapshot and in its `.rbc` sidecar.
#[derive(Debug, Clone, Serialize, Deserialize)]
struct SnapMeta {
    device: String,
    created: i64,
    schema: u32,
    /// Per device, the last batch seq this snapshot includes.
    covers: BTreeMap<String, i64>,
    app_version: String,
}

impl SnapMeta {
    fn covered(&self, device: &Uuid) -> i64 {
        self.covers.get(&device.to_string()).copied().unwrap_or(0)
    }
}

#[derive(Default, Serialize, Deserialize)]
struct Rows {
    cols: Vec<String>,
    rows: Vec<Vec<serde_json::Value>>,
}

#[derive(Serialize, Deserialize)]
struct Batch {
    device: String,
    seq: i64,
    schema: u32,
    tables: BTreeMap<String, Rows>,
    /// Child rows of every record in the batch (they travel with the record).
    children: BTreeMap<String, Rows>,
}

/// Local sync configuration and progress (`sync_state`, `sync_cursor`).
struct State {
    device: Uuid,
    folder: String,
    sync_id: [u8; 16],
    epoch: u32,
    key: SecretKey,
    /// Keys of earlier epochs, for files written before a rotation.
    older: Vec<(u32, SecretKey)>,
    watermark: i64,
    own_seq: i64,
    last_sync_at: Option<i64>,
    cursors: HashMap<Uuid, i64>,
    /// Removed devices and the last of their batches that still counts.
    removed: HashMap<Uuid, i64>,
}

impl State {
    fn load(c: &Connection) -> Result<Self, SyncError> {
        type Row = (Uuid, Option<String>, Option<[u8; 16]>, Option<u32>, Option<Vec<u8>>, i64, i64, Option<i64>);
        let row: Option<Row> = c
            .query_row(
                "SELECT device_id, folder, sync_id, key_epoch, sync_key, push_watermark, own_seq, last_sync_at
                 FROM sync_state WHERE id = 1",
                [],
                |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?, r.get(5)?, r.get(6)?, r.get(7)?)),
            )
            .optional()?;
        let Some((device, folder, Some(sync_id), Some(epoch), Some(key), watermark, own_seq, last_sync_at)) = row
        else {
            return Err(SyncError::NotConfigured);
        };
        let key = SecretKey::from_slice(&Zeroizing::new(key))?;
        let cursors = c
            .prepare("SELECT device_id, seq FROM sync_cursor")?
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
            .collect::<Result<_, _>>()?;
        let older = c
            .prepare("SELECT epoch, key FROM sync_epoch WHERE epoch <> ?1 ORDER BY epoch DESC")?
            .query_map([epoch], |r| Ok((r.get::<_, u32>(0)?, Zeroizing::new(r.get::<_, Vec<u8>>(1)?))))?
            .map(|r| {
                let (e, k) = r?;
                Ok((e, SecretKey::from_slice(&k)?))
            })
            .collect::<CoreResult<_>>()?;
        let removed = c
            .prepare("SELECT device_id, ifnull(removed_after, 0) FROM sync_member WHERE removed = 1")?
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
            .collect::<Result<_, _>>()?;
        Ok(Self {
            device,
            folder: folder.unwrap_or_default(),
            sync_id,
            epoch,
            key,
            older,
            watermark,
            own_seq,
            last_sync_at,
            cursors,
            removed,
        })
    }

    fn keys(&self) -> Keyring {
        Keyring::new(
            GroupKeys::new(self.sync_id, self.epoch, &self.key),
            self.older.iter().map(|(e, k)| GroupKeys::new(self.sync_id, *e, k)).collect(),
        )
    }

    /// Store path of `rel` (a path inside the group folder).
    fn path(&self, rel: &str) -> String {
        let group = hex(&self.sync_id);
        [self.folder.trim_matches('/'), &group, rel].iter().filter(|p| !p.is_empty()).copied().collect::<Vec<_>>().join("/")
    }
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

#[derive(Debug, Clone)]
struct SnapRef {
    name: String,
    created: i64,
}

impl SnapRef {
    fn data(&self) -> String {
        format!("snapshots/{}.rbs", self.name)
    }
    fn sidecar(&self) -> String {
        format!("snapshots/{}.rbc", self.name)
    }
}

/// What's on the remote: complete snapshots (newest first) and batch seqs with sizes.
#[derive(Default)]
struct Listing {
    snapshots: Vec<SnapRef>,
    batches: HashMap<Uuid, BTreeMap<i64, u64>>,
}

impl Listing {
    /// Whether some device's next batch is missing (compacted away), so only a
    /// snapshot can bring this device up to date.
    fn has_gap(&self, cursors: &HashMap<Uuid, i64>, newest: Option<&SnapMeta>) -> bool {
        let cursor = |d: &Uuid| cursors.get(d).copied().unwrap_or(0);
        let next_missing = |d: &Uuid| !self.batches.get(d).is_some_and(|s| s.contains_key(&(cursor(d) + 1)));
        let ahead = self.batches.iter().any(|(d, seqs)| seqs.range(cursor(d) + 1..).next().is_some() && next_missing(d));
        let behind_snapshot = newest.is_some_and(|m| {
            m.covers.iter().any(|(d, &seq)| Uuid::parse_str(d).is_ok_and(|d| seq > cursor(&d) && next_missing(&d)))
        });
        ahead || behind_snapshot
    }
}

pub struct Engine<'a, D: Database> {
    db: &'a D,
    store: &'a dyn RemoteStore,
    work_dir: PathBuf,
    pub limits: Limits,
    /// Added to the clock for time-based decisions; lets tests skip ahead.
    clock_offset_ms: i64,
}

impl<'a, D: Database> Engine<'a, D> {
    pub fn new(db: &'a D, store: &'a dyn RemoteStore, work_dir: &Path) -> Self {
        Self { db, store, work_dir: work_dir.to_path_buf(), limits: Limits::default(), clock_offset_ms: 0 }
    }

    #[cfg(test)]
    fn skip_ahead(&mut self, ms: i64) {
        self.clock_offset_ms += ms;
    }

    /// The time used for retention, compaction and "last sync".
    fn now(&self) -> i64 {
        hlc::now() + self.clock_offset_ms
    }

    /// Starts a new group with this device's data ("Set up sync").
    pub fn create_group(&self, device_name: &str, folder: &str) -> Result<SyncReport, SyncError> {
        let sync_id: [u8; 16] = crypto::random_bytes();
        let key = SecretKey::generate();
        let st = self.db.with(|c| configure(c, device_name, folder, sync_id, 1, &key))?;
        self.store.ensure_dir(&st.path(""))?;
        self.write_meta(&st, &st.keys())?;
        self.sync()
    }

    /// Joins an existing group with the key from a pairing code (the key of
    /// the group's current epoch).
    pub fn join_group(&self, device_name: &str, folder: &str, sync_id: [u8; 16], key: &SecretKey)
        -> Result<SyncReport, SyncError> {
        // Check the key before touching local state.
        let meta = self.read_meta(&State {
            device: Uuid::nil(),
            folder: folder.into(),
            sync_id,
            epoch: 0,
            key: key.clone(),
            older: Vec::new(),
            watermark: 0,
            own_seq: 0,
            last_sync_at: None,
            cursors: HashMap::new(),
            removed: HashMap::new(),
        })?;
        GroupKeys::new(sync_id, meta.epoch, key).verify_key_check(&key_check(&meta)?)?;
        self.db.with(|c| configure(c, device_name, folder, sync_id, meta.epoch, key))?;
        self.sync()
    }

    /// Marks a device for removal; the next sync rotates the key without it.
    /// With `erase` the device is also asked to erase its data.
    pub fn request_removal(&self, device: Uuid, erase: bool) -> Result<(), SyncError> {
        self.db.with(|c| {
            let st = State::load(c)?;
            if device == st.device {
                return Err(SyncError::Core(CoreError::NotFound));
            }
            let n = c.execute(
                "UPDATE sync_member SET remove_pending = 1, erase = ?2 WHERE device_id = ?1 AND removed = 0",
                params![device, erase],
            )?;
            if n == 0 { Err(SyncError::Core(CoreError::NotFound)) } else { Ok(()) }
        })
    }

    /// The group's devices, from their `devices/` files; removed ones are left out.
    pub fn devices(&self) -> Result<Vec<DeviceInfo>, SyncError> {
        let st = self.db.with(|c| State::load(c))?;
        let keys = st.keys();
        let mut out = Vec::new();
        for e in self.list(&st.path("devices"))? {
            let rel = format!("devices/{}", e.name);
            let Some(id) = e.name.strip_suffix(".rbd").and_then(|n| Uuid::parse_str(n).ok()) else { continue };
            if e.is_dir || st.removed.contains_key(&id) {
                continue;
            }
            let pt = match keys.open(Kind::Device, &rel, &self.store.get(&st.path(&rel))?).map_err(SyncError::from) {
                Err(SyncError::UnknownEpoch) => continue,
                other => other?,
            };
            out.push(serde_json::from_slice(&pt).map_err(|_| SyncError::Corrupt)?);
        }
        Ok(out)
    }

    /// One full cycle. Records the outcome (last sync time or error code) locally.
    pub fn sync(&self) -> Result<SyncReport, SyncError> {
        let result = self.cycle();
        let now = self.now();
        let recorded = self.db.with(|c| -> CoreResult<()> {
            match &result {
                Ok(_) => c.execute("UPDATE sync_state SET last_sync_at = ?1, last_error = NULL WHERE id = 1", [now])?,
                Err(e) => c.execute("UPDATE sync_state SET last_error = ?1 WHERE id = 1", [e.code()])?,
            };
            Ok(())
        });
        let report = result?;
        recorded?;
        Ok(report)
    }

    fn cycle(&self) -> Result<SyncReport, SyncError> {
        let mut st = self.db.with(|c| State::load(c))?;
        self.store.prefetch(&st.path(""))?;
        self.pin_members(&st, &st.keys())?;
        // Key rotations by other devices come first: later files use their keys.
        if self.roll_back_lost_rotation(&st)? {
            st = self.db.with(|c| State::load(c))?;
        }
        while self.adopt_rotation(&st)? {
            st = self.db.with(|c| State::load(c))?;
        }
        let keys = st.keys();
        self.check_meta(&st, &keys)?;
        self.check_erased(&st)?;
        let mut listing = self.listing(&st)?;
        let now = self.now();
        let first = st.last_sync_at.is_none();
        let rejoin = st.last_sync_at.is_some_and(|t| now - t > self.limits.tombstone_retention_ms);

        // 1. Decide whether a snapshot is needed, then download everything new.
        let readable = self.newest_readable(&st, &keys, &listing)?;
        let newest = readable.as_ref().map(|(_, m)| m.clone());
        let mut cursors = st.cursors.clone();
        let mut snapshot = None;
        if (first || rejoin || listing.has_gap(&cursors, newest.as_ref()))
            && let Some((s, _)) = &readable
        {
            let (db, meta) = self.download_snapshot(&st, &keys, s)?;
            for (d, &seq) in &meta.covers {
                if let Ok(d) = Uuid::parse_str(d) {
                    let c = cursors.entry(d).or_insert(0);
                    *c = (*c).max(seq);
                }
            }
            snapshot = Some((db, meta));
        }
        if listing.has_gap(&cursors, newest.as_ref()) {
            return Err(SyncError::MissingData);
        }
        let mut batches = Vec::new();
        for (device, seqs) in &listing.batches {
            for &seq in seqs.range(cursors.get(device).copied().unwrap_or(0) + 1..).map(|(s, _)| s) {
                batches.push(self.download_batch(&st, &keys, *device, seq)?);
            }
        }

        // 2. Apply and collect local changes, in one transaction.
        let input = ApplyInput {
            snapshot: snapshot.as_ref().map(|(db, meta)| (db, meta)),
            batches: &batches,
            rejoin,
            purge_before: now - self.limits.tombstone_retention_ms,
            tombstone_retention_ms: self.limits.tombstone_retention_ms,
        };
        let applied = self.db.with(|c| apply(c, &st, &input))?;
        let snapshot_applied = input.snapshot.is_some();
        drop(snapshot);
        for b in &batches {
            let c = cursors.entry(Uuid::parse_str(&b.device).map_err(|_| SyncError::Corrupt)?).or_insert(0);
            *c = (*c).max(b.seq);
        }
        let mut report = SyncReport {
            pulled: applied.outcome.rows_taken(),
            pushed: 0,
            snapshot_applied,
            snapshot_published: false,
            rotated: false,
            clock_ahead_ms: Some(hlc::ahead_of_wall(applied.max_remote))
                .filter(|&ms| ms > self.limits.clock_warning_ms)
                .unwrap_or(0),
        };

        // 3. Push. A seq already on the remote (an upload whose response was
        //    lost) is never reused, so no device misses a batch it already saw.
        if let Some((tables, children, count)) = applied.push {
            let remote_max = listing.batches.get(&st.device).and_then(|s| s.keys().next_back()).copied().unwrap_or(0);
            let seq = st.own_seq.max(remote_max) + 1;
            cursors.insert(st.device, seq);
            if first {
                // A device that already had data publishes its merged state as
                // a snapshot (which also stands for its batch `seq`).
                let snap = self.publish_snapshot(&st, &keys, &cursors)?;
                listing.snapshots.insert(0, snap);
                report.snapshot_published = true;
            } else {
                let batch = Batch {
                    device: st.device.to_string(),
                    seq,
                    schema: storage::SCHEMA_VERSION,
                    tables,
                    children,
                };
                let json = Zeroizing::new(serde_json::to_vec(&batch).expect("serializable"));
                let packed = miniz_oxide::deflate::compress_to_vec(&json, 6);
                let rel = format!("batches/{}/{seq:010}.rbb", st.device);
                if !listing.batches.contains_key(&st.device) {
                    self.store.ensure_dir(&st.path(&format!("batches/{}", st.device)))?;
                }
                let sealed = keys.seal(Kind::Batch, &rel, &packed);
                self.store.put(&st.path(&rel), &sealed)?;
                listing.batches.entry(st.device).or_default().insert(seq, sealed.len() as u64);
            }
            self.db.with(|c| -> CoreResult<()> {
                c.execute(
                    "UPDATE sync_state SET push_watermark = ?1, own_seq = ?2 WHERE id = 1",
                    params![applied.watermark, seq],
                )?;
                set_cursor(c, st.device, seq)
            })?;
            report.pushed = count;
        }

        self.publish_device(&st, &keys, now)?;
        // 4. Compaction.
        if self.compact(&st, &keys, &mut listing, &cursors, now)? {
            report.snapshot_published = true;
        }
        // 5. Devices removed here: rotate the key without them.
        if self.rotate_pending(&st, &cursors)? {
            report.snapshot_published = true;
            report.rotated = true;
        }
        Ok(report)
    }

    fn read_meta(&self, st: &State) -> Result<Meta, SyncError> {
        let raw = match self.store.get(&st.path("meta.json")) {
            Err(RemoteError::NotFound) => return Err(SyncError::GroupMissing),
            other => other?,
        };
        let meta: Meta = serde_json::from_slice(&raw).map_err(|_| SyncError::Corrupt)?;
        if meta.format > META_FORMAT {
            return Err(SyncError::UpdateRequired);
        }
        if meta.sync_id != hex(&st.sync_id) {
            return Err(SyncError::Corrupt);
        }
        Ok(meta)
    }

    fn write_meta(&self, st: &State, keys: &Keyring) -> Result<(), SyncError> {
        let meta = Meta {
            format: META_FORMAT,
            sync_id: hex(&st.sync_id),
            epoch: keys.epoch(),
            key_check: B64.encode(keys.current().key_check()),
        };
        self.store.put(&st.path("meta.json"), &serde_json::to_vec(&meta).expect("serializable"))?;
        Ok(())
    }

    /// Verifies `meta.json` against the current key. A rotation interrupted
    /// before it updated `meta.json` leaves it one epoch behind: repaired here.
    fn check_meta(&self, st: &State, keys: &Keyring) -> Result<(), SyncError> {
        let meta = self.read_meta(st)?;
        if meta.epoch < keys.epoch() {
            return self.write_meta(st, keys);
        }
        if meta.epoch > keys.epoch() {
            // A newer epoch without a rotation record this device can use.
            return Err(SyncError::WrongKey);
        }
        Ok(keys.current().verify_key_check(&key_check(&meta)?)?)
    }

    fn list(&self, dir: &str) -> Result<Vec<RemoteEntry>, SyncError> {
        match self.store.list(dir) {
            Err(RemoteError::NotFound) => Ok(Vec::new()),
            other => Ok(other?),
        }
    }

    fn listing(&self, st: &State) -> Result<Listing, SyncError> {
        let mut out = Listing::default();
        let entries = self.list(&st.path("snapshots"))?;
        let has = |name: &str| entries.iter().any(|e| e.name == name);
        for e in &entries {
            let Some(name) = e.name.strip_suffix(".rbs") else { continue };
            let Some((created, device)) = name.split_once('-') else { continue };
            // Only complete snapshots: the sidecar is uploaded last.
            if let (Ok(created), Ok(_)) = (created.parse(), Uuid::parse_str(device))
                && has(&format!("{name}.rbc"))
            {
                out.snapshots.push(SnapRef { name: name.into(), created });
            }
        }
        out.snapshots.sort_by(|a, b| b.created.cmp(&a.created).then(b.name.cmp(&a.name)));
        for dir in self.list(&st.path("batches"))? {
            let Ok(device) = Uuid::parse_str(&dir.name) else { continue };
            if !dir.is_dir {
                continue;
            }
            let seqs = out.batches.entry(device).or_default();
            for f in self.list(&st.path(&format!("batches/{device}")))? {
                if let Some(seq) = f.name.strip_suffix(".rbb").and_then(|s| s.parse().ok()) {
                    seqs.insert(seq, f.size);
                }
            }
        }
        Ok(out)
    }

    fn sidecar(&self, st: &State, keys: &Keyring, s: &SnapRef) -> Result<SnapMeta, SyncError> {
        let rel = s.sidecar();
        let pt = keys.open(Kind::Covers, &rel, &self.store.get(&st.path(&rel))?)?;
        serde_json::from_slice(&pt).map_err(|_| SyncError::Corrupt)
    }

    fn readable_sidecar(&self, st: &State, keys: &Keyring, s: &SnapRef) -> Result<Option<SnapMeta>, SyncError> {
        match self.sidecar(st, keys, s) {
            Err(SyncError::UnknownEpoch) => Ok(None),
            other => other.map(Some),
        }
    }

    /// The newest snapshot this device can read (one written under a key it
    /// never had, e.g. before it joined, doesn't count).
    fn newest_readable(&self, st: &State, keys: &Keyring, listing: &Listing) -> Result<Option<(SnapRef, SnapMeta)>, SyncError> {
        for s in &listing.snapshots {
            if let Some(m) = self.readable_sidecar(st, keys, s)? {
                return Ok(Some((s.clone(), m)));
            }
        }
        Ok(None)
    }

    /// Pins the keys of devices seen for the first time (from their
    /// `devices/` files). Pinned keys never change afterwards.
    fn pin_members(&self, st: &State, keys: &Keyring) -> Result<(), SyncError> {
        let known: Vec<Uuid> = self.db.with(|c| -> CoreResult<_> {
            Ok(c.prepare("SELECT device_id FROM sync_member")?.query_map([], |r| r.get(0))?.collect::<Result<_, _>>()?)
        })?;
        for e in self.list(&st.path("devices"))? {
            let Some(id) = e.name.strip_suffix(".rbd").and_then(|n| Uuid::parse_str(n).ok()) else { continue };
            if e.is_dir || known.contains(&id) {
                continue;
            }
            let rel = format!("devices/{}", e.name);
            let info: DeviceInfo = match keys.open(Kind::Device, &rel, &self.store.get(&st.path(&rel))?).map_err(SyncError::from) {
                Ok(pt) => serde_json::from_slice(&pt).map_err(|_| SyncError::Corrupt)?,
                Err(SyncError::UnknownEpoch) => continue,
                Err(e) => return Err(e),
            };
            let decode = |s: &str| -> Result<[u8; 32], SyncError> {
                B64.decode(s).ok().and_then(|v| v.try_into().ok()).ok_or(SyncError::Corrupt)
            };
            let (box_public, sign_public) = (decode(&info.box_public)?, decode(&info.sign_public)?);
            if info.id != id.to_string() {
                return Err(SyncError::Corrupt);
            }
            self.db.with(|c| -> CoreResult<()> {
                c.execute(
                    "INSERT OR IGNORE INTO sync_member (device_id, name, box_public, sign_public) VALUES (?1, ?2, ?3, ?4)",
                    params![id, info.name, &box_public[..], &sign_public[..]],
                )?;
                Ok(())
            })?;
        }
        Ok(())
    }

    /// Adopts the next epoch's key if another device rotated it. Returns
    /// whether it did (then there may be another one after it).
    fn adopt_rotation(&self, st: &State) -> Result<bool, SyncError> {
        let next = st.epoch + 1;
        let data = match self.store.get(&st.path(&rotation::record_path(next))) {
            Err(RemoteError::NotFound) => return Ok(false),
            other => other?,
        };
        // The signer may have joined since this device last looked.
        self.pin_members(st, &st.keys())?;
        let pinned = self.db.with(|c| -> CoreResult<HashMap<Uuid, [u8; 32]>> {
            Ok(c.prepare("SELECT device_id, sign_public FROM sync_member WHERE removed = 0")?
                .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
                .collect::<Result<_, _>>()?)
        })?;
        let r = Rotation::verify(&data, &hex(&st.sync_id), next, |d| pinned.get(d).copied())?;
        if r.removed.contains(&st.device) {
            return Err(self.removed_by(st, &r));
        }
        if !r.remaining.contains(&st.device) {
            return Err(SyncError::Removed);
        }
        let rel = rotation::key_path(next, r.signer, st.device);
        let sealed = self.store.get(&st.path(&rel))?;
        if r.key_files.get(&st.device) != Some(&rotation::sha256_hex(&sealed)) {
            return Err(SyncError::RotationUntrusted);
        }
        let secret = self.db.with(|c| identity::keys(c))?.ok_or(SyncError::NotConfigured)?.box_secret;
        let key = rotation::open_key(&st.sync_id, next, st.device, &secret, &sealed)?;
        self.db.with(|c| adopt(c, st, &r, &key))?;
        Ok(true)
    }

    /// On a store without atomic create (Google Drive), two devices can
    /// both believe they rotated the same epoch; the earliest record is the
    /// real one. A device whose key isn't the one that record gives it lost
    /// such a race: it drops what it wrote under its own key, takes the
    /// winner's, and syncs as if it had just joined with its data (snapshot,
    /// then a snapshot of the merged state). Removals it made that the winner
    /// didn't are requested again. Returns whether it rolled back.
    fn roll_back_lost_rotation(&self, st: &State) -> Result<bool, SyncError> {
        if self.store.atomic_create() || st.epoch <= 1 {
            return Ok(false);
        }
        let data = match self.store.get(&st.path(&rotation::record_path(st.epoch))) {
            Err(RemoteError::NotFound) => return Ok(false),
            other => other?,
        };
        // Including members this device removed: its own removals may be the lost ones.
        let pinned = self.db.with(|c| -> CoreResult<HashMap<Uuid, [u8; 32]>> {
            Ok(c.prepare("SELECT device_id, sign_public FROM sync_member")?
                .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
                .collect::<Result<_, _>>()?)
        })?;
        let r = Rotation::verify(&data, &hex(&st.sync_id), st.epoch, |d| pinned.get(d).copied())?;
        if r.removed.contains(&st.device) {
            return Err(self.removed_by(st, &r));
        }
        // Our own record, or one from before this device joined (its key came
        // from a pairing code).
        if r.signer == st.device || !r.remaining.contains(&st.device) {
            return Ok(false);
        }
        let sealed = self.store.get(&st.path(&rotation::key_path(st.epoch, r.signer, st.device)))?;
        if r.key_files.get(&st.device) != Some(&rotation::sha256_hex(&sealed)) {
            return Err(SyncError::RotationUntrusted);
        }
        let secret = self.db.with(|c| identity::keys(c))?.ok_or(SyncError::NotConfigured)?.box_secret;
        let key = rotation::open_key(&st.sync_id, st.epoch, st.device, &secret, &sealed)?;
        if key.expose() == st.key.expose() {
            return Ok(false);
        }

        // Lost. Remove what only our key opens: our key files, our batches
        // since the winner's cutoff, our snapshots (the merged one replaces them).
        let mine = st.device.to_string();
        let own_keys = format!("keys/e{:06}/{mine}", st.epoch);
        for f in self.list(&st.path(&own_keys))? {
            self.store.delete(&st.path(&format!("{own_keys}/{}", f.name)))?;
        }
        let cutoff = r.cutoff.get(&st.device).copied().unwrap_or(0);
        for f in self.list(&st.path(&format!("batches/{mine}")))? {
            let seq: i64 = f.name.trim_end_matches(".rbb").parse().unwrap_or(0);
            if seq > cutoff {
                self.store.delete(&st.path(&format!("batches/{mine}/{}", f.name)))?;
            }
        }
        for f in self.list(&st.path("snapshots"))? {
            if f.name.contains(&mine) {
                self.store.delete(&st.path(&format!("snapshots/{}", f.name)))?;
            }
        }
        self.db.with(|c| -> CoreResult<()> {
            for (device, removed) in c
                .prepare("SELECT device_id, removed FROM sync_member")?
                .query_map([], |r| Ok((r.get::<_, Uuid>(0)?, r.get::<_, bool>(1)?)))?
                .collect::<Result<Vec<_>, _>>()?
            {
                if removed && r.remaining.contains(&device) {
                    c.execute(
                        "UPDATE sync_member SET removed = 0, remove_pending = 1, removed_after = NULL
                         WHERE device_id = ?1",
                        [device],
                    )?;
                }
            }
            adopt(c, st, &r, &key)?;
            c.execute("UPDATE sync_state SET push_watermark = 0, last_sync_at = NULL WHERE id = 1", [])?;
            Ok(())
        })?;
        let st = self.db.with(|c| State::load(c))?;
        self.write_meta(&st, &st.keys())?;
        Ok(true)
    }

    /// This device is among the ones `r` removes. If it was asked to erase its
    /// data, it reports that first (best effort: it erases either way).
    fn removed_by(&self, st: &State, r: &Rotation) -> SyncError {
        if !r.erases(&st.device) {
            return SyncError::Removed;
        }
        let report = Erased { sync_id: hex(&st.sync_id), device: st.device, erased_at: self.now() };
        if let Ok(Some(keys)) = self.db.with(|c| identity::keys(c)) {
            let _ = self.store.put(&st.path(&rotation::erased_path(st.device)), &report.sign(&keys.signing));
        }
        let by = self
            .db
            .with(|c| -> CoreResult<Option<String>> {
                Ok(c.query_row("SELECT name FROM sync_member WHERE device_id = ?1", [r.signer], |r| r.get(0))
                    .optional()?)
            })
            .ok()
            .flatten()
            .unwrap_or_default();
        SyncError::Erase { by }
    }

    /// Records the erase reports of removed devices that were asked to erase
    /// their data. A report that doesn't verify is ignored.
    fn check_erased(&self, st: &State) -> Result<(), SyncError> {
        let waiting: Vec<(Uuid, [u8; 32])> = self.db.with(|c| -> CoreResult<_> {
            Ok(c.prepare(
                "SELECT device_id, sign_public FROM sync_member WHERE removed = 1 AND erase = 1 AND erased_at IS NULL",
            )?
            .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))?
            .collect::<Result<_, _>>()?)
        })?;
        for (device, key) in waiting {
            let data = match self.store.get(&st.path(&rotation::erased_path(device))) {
                Err(RemoteError::NotFound) => continue,
                other => other?,
            };
            let Ok(report) = Erased::verify(&data, &hex(&st.sync_id), device, &key) else { continue };
            self.db.with(|c| -> CoreResult<()> {
                c.execute(
                    "UPDATE sync_member SET erased_at = ?2 WHERE device_id = ?1",
                    params![device, report.erased_at],
                )?;
                Ok(())
            })?;
        }
        Ok(())
    }

    /// Removes the devices marked for removal: seals a new key to everyone
    /// else, publishes the signed rotation (if no other device rotated this
    /// epoch first), then re-keys the remote state. Returns whether it rotated.
    fn rotate_pending(&self, st: &State, cursors: &HashMap<Uuid, i64>) -> Result<bool, SyncError> {
        type Member = (Uuid, [u8; 32], bool, bool);
        let members: Vec<Member> = self.db.with(|c| -> CoreResult<_> {
            Ok(c.prepare("SELECT device_id, box_public, remove_pending, erase FROM sync_member WHERE removed = 0")?
                .query_map([], |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?)))?
                .collect::<Result<_, _>>()?)
        })?;
        let removed: Vec<Uuid> = members.iter().filter(|m| m.2 && m.0 != st.device).map(|m| m.0).collect();
        let erase: Vec<Uuid> = members.iter().filter(|m| removed.contains(&m.0) && m.3).map(|m| m.0).collect();
        if removed.is_empty() {
            return Ok(false);
        }
        let next = st.epoch + 1;
        let key = SecretKey::generate();
        let mut key_files = BTreeMap::new();
        for (device, box_public, _, _) in members.iter().filter(|m| !removed.contains(&m.0)) {
            let sealed = rotation::seal_key(&st.sync_id, next, *device, box_public, &key);
            let rel = rotation::key_path(next, st.device, *device);
            self.store.ensure_dir(&st.path(&format!("keys/e{next:06}/{}", st.device)))?;
            self.store.put(&st.path(&rel), &sealed)?;
            key_files.insert(*device, rotation::sha256_hex(&sealed));
        }
        let record = Rotation {
            format: 1,
            sync_id: hex(&st.sync_id),
            epoch: next,
            signer: st.device,
            removed: removed.clone(),
            remaining: key_files.keys().copied().collect(),
            key_files,
            cutoff: cursors.iter().map(|(d, s)| (*d, *s)).collect(),
            created: self.now(),
            erase,
        };
        let signing = self.db.with(|c| identity::keys(c))?.ok_or(SyncError::NotConfigured)?.signing;
        if !self.store.put_new(&st.path(&rotation::record_path(next)), &record.sign(&signing))? {
            // Another device rotated this epoch first: drop ours. The next
            // cycle adopts theirs and, if still needed, removes on top of it.
            for device in record.remaining {
                self.store.delete(&st.path(&rotation::key_path(next, st.device, device)))?;
            }
            return Ok(false);
        }
        self.db.with(|c| adopt(c, st, &record, &key))?;
        // Everything from now on is under the new key: a snapshot of the whole
        // state (so devices joining later need nothing older), meta.json, and
        // the device files.
        let st = self.db.with(|c| State::load(c))?;
        let keys = st.keys();
        self.publish_snapshot(&st, &keys, cursors)?;
        self.write_meta(&st, &keys)?;
        for device in &removed {
            self.store.delete(&st.path(&format!("devices/{device}.rbd")))?;
        }
        self.publish_device(&st, &keys, self.now())?;
        Ok(true)
    }

    fn download_snapshot(&self, st: &State, keys: &Keyring, s: &SnapRef) -> Result<(ScratchDb, SnapMeta), SyncError> {
        let rel = s.data();
        let raw = self.store.get(&st.path(&rel))?;
        let (meta, key, db) = keys.open_snapshot(&rel, &raw)?;
        let meta: SnapMeta = serde_json::from_slice(meta).map_err(|_| SyncError::Corrupt)?;
        if meta.schema > storage::SCHEMA_VERSION {
            return Err(SyncError::UpdateRequired);
        }
        let scratch = ScratchDb::with_key(&self.work_dir, "snapshot", key);
        fs::write(&scratch.path, db)?;
        // Checks page HMACs and upgrades an older schema, like a backup.
        let conn = scratch.open().map_err(|e| match e {
            CoreError::WrongKeyOrCorrupt => SyncError::Corrupt,
            other => other.into(),
        })?;
        let ok: String = conn.query_row("PRAGMA quick_check", [], |r| r.get(0)).map_err(|_| SyncError::Corrupt)?;
        if ok != "ok" {
            return Err(SyncError::Corrupt);
        }
        conn.pragma_update(None, "journal_mode", "DELETE")?;
        Ok((scratch, meta))
    }

    /// Downloads one batch. Batches that don't count come back empty (so the
    /// cursor still moves past them): a removed device's batches after its
    /// cutoff, and batches under a key epoch this device never had (written
    /// by a device that hadn't seen a rotation yet; it re-sends them).
    fn download_batch(&self, st: &State, keys: &Keyring, device: Uuid, seq: i64) -> Result<Batch, SyncError> {
        let skipped = || Batch {
            device: device.to_string(),
            seq,
            schema: storage::SCHEMA_VERSION,
            tables: BTreeMap::new(),
            children: BTreeMap::new(),
        };
        if st.removed.get(&device).is_some_and(|&last| seq > last) {
            return Ok(skipped());
        }
        let rel = format!("batches/{device}/{seq:010}.rbb");
        let packed = match keys.open(Kind::Batch, &rel, &self.store.get(&st.path(&rel))?).map_err(SyncError::from) {
            Err(SyncError::UnknownEpoch) => return Ok(skipped()),
            other => other?,
        };
        let json = Zeroizing::new(
            miniz_oxide::inflate::decompress_to_vec_with_limit(&packed, MAX_BATCH_BYTES)
                .map_err(|_| SyncError::Corrupt)?,
        );
        let batch: Batch = serde_json::from_slice(&json).map_err(|_| SyncError::Corrupt)?;
        if batch.schema > storage::SCHEMA_VERSION {
            return Err(SyncError::UpdateRequired);
        }
        if batch.device != device.to_string() || batch.seq != seq {
            return Err(SyncError::Corrupt);
        }
        Ok(batch)
    }

    /// Uploads a snapshot of the local state, including the batches in `covers`.
    fn publish_snapshot(&self, st: &State, keys: &Keyring, covers: &HashMap<Uuid, i64>) -> Result<SnapRef, SyncError> {
        let created = self.now();
        let scratch = self.db.with(|c| export_snapshot(c, &self.work_dir))?;
        let db = fs::read(&scratch.path)?;
        let meta = SnapMeta {
            device: st.device.to_string(),
            created,
            schema: storage::SCHEMA_VERSION,
            covers: covers.iter().map(|(d, s)| (d.to_string(), *s)).collect(),
            app_version: env!("CARGO_PKG_VERSION").into(),
        };
        let meta = serde_json::to_vec(&meta).expect("serializable");
        let s = SnapRef { name: format!("{created:020}-{}", st.device), created };
        self.store.ensure_dir(&st.path("snapshots"))?;
        self.store.put(&st.path(&s.data()), &keys.seal_snapshot(&s.data(), &meta, &scratch.key, &db))?;
        self.store.put(&st.path(&s.sidecar()), &keys.seal(Kind::Covers, &s.sidecar(), &meta))?;
        Ok(s)
    }

    /// Uploads this device's file, unless the one on the remote is recent and
    /// otherwise the same.
    fn publish_device(&self, st: &State, keys: &Keyring, now: i64) -> Result<(), SyncError> {
        let id = self.db.with(|c| identity::get(c))?.ok_or(SyncError::NotConfigured)?;
        let info = DeviceInfo {
            id: st.device.to_string(),
            name: id.name,
            platform: std::env::consts::OS.into(),
            app_version: env!("CARGO_PKG_VERSION").into(),
            last_sync: now,
            box_public: B64.encode(id.box_public),
            sign_public: B64.encode(id.sign_public),
        };
        let rel = format!("devices/{}.rbd", st.device);
        let published = match self.store.get(&st.path(&rel)) {
            Err(RemoteError::NotFound) => None,
            // Only the current key counts: after a rotation the file is due again.
            other => keys.current().open(Kind::Device, &rel, &other?).ok(),
        };
        let published = published.and_then(|pt| serde_json::from_slice::<DeviceInfo>(&pt).ok());
        if published.is_some_and(|p| {
            (now - p.last_sync).abs() < self.limits.device_file_interval_ms
                && DeviceInfo { last_sync: now, ..p } == info
        }) {
            return Ok(());
        }
        self.store.ensure_dir(&st.path("devices"))?;
        let json = serde_json::to_vec(&info).expect("serializable");
        self.store.put(&st.path(&rel), &keys.seal(Kind::Device, &rel, &json))?;
        Ok(())
    }

    /// Writes a snapshot when many batches aren't covered by one, then removes
    /// what nobody needs any more: batches covered by the newest snapshot that
    /// is at least `batch_retention` old (the anchor), and snapshots other than
    /// the two newest and the anchor. Deleting is idempotent, so devices racing
    /// here is harmless. Returns whether a snapshot was written.
    fn compact(&self, st: &State, keys: &Keyring, listing: &mut Listing, cursors: &HashMap<Uuid, i64>, now: i64)
        -> Result<bool, SyncError> {
        let newest = self.newest_readable(st, keys, listing)?.map(|(s, m)| (s.created, m));
        let (mut files, mut bytes) = (0usize, 0u64);
        for (device, seqs) in &listing.batches {
            let covered = newest.as_ref().map_or(0, |(_, m)| m.covered(device));
            for (_, size) in seqs.range(covered + 1..) {
                files += 1;
                bytes += size;
            }
        }
        let due = newest.as_ref().is_none_or(|(created, _)| now - created >= self.limits.snapshot_interval_ms);
        let mut published = false;
        if due && (files > self.limits.compact_files || bytes > self.limits.compact_bytes) {
            let s = self.publish_snapshot(st, keys, cursors)?;
            listing.snapshots.insert(0, s);
            published = true;
        }

        let anchor = listing.snapshots.iter().find(|s| now - s.created >= self.limits.batch_retention_ms).cloned();
        if let Some(anchor) = &anchor
            && let Some(meta) = self.readable_sidecar(st, keys, anchor)?
        {
            for (device, seqs) in &listing.batches {
                for (seq, _) in seqs.range(..=meta.covered(device)) {
                    self.store.delete(&st.path(&format!("batches/{device}/{seq:010}.rbb")))?;
                }
            }
        }
        for s in listing.snapshots.iter().skip(2) {
            if anchor.as_ref().is_some_and(|a| a.name == s.name) {
                continue;
            }
            // Sidecar first: without it the snapshot counts as incomplete.
            self.store.delete(&st.path(&s.sidecar()))?;
            self.store.delete(&st.path(&s.data()))?;
        }
        Ok(published)
    }
}

fn key_check(meta: &Meta) -> Result<Vec<u8>, SyncError> {
    B64.decode(&meta.key_check).map_err(|_| SyncError::Corrupt)
}

/// Stores a new group connection; progress starts from zero.
fn configure(c: &Connection, device_name: &str, folder: &str, sync_id: [u8; 16], epoch: u32, key: &SecretKey)
    -> Result<State, SyncError> {
    let me = identity::ensure(c, device_name)?;
    c.execute(
        "UPDATE sync_state SET folder = ?1, sync_id = ?2, key_epoch = ?3, sync_key = ?4, push_watermark = 0,
             own_seq = 0, last_sync_at = NULL, last_error = NULL
         WHERE id = 1",
        params![folder, &sync_id[..], epoch, &key.expose()[..]],
    )?;
    c.execute_batch("DELETE FROM sync_cursor; DELETE FROM sync_epoch; DELETE FROM sync_member;")?;
    c.execute("INSERT INTO sync_epoch (epoch, key) VALUES (?1, ?2)", params![epoch, &key.expose()[..]])?;
    c.execute(
        "INSERT INTO sync_member (device_id, name, box_public, sign_public) VALUES (?1, ?2, ?3, ?4)",
        params![me.device_id, me.name, &me.box_public[..], &me.sign_public[..]],
    )?;
    State::load(c)
}

/// The code that lets another device join this device's group.
pub fn pairing_code(c: &Connection) -> Result<super::pairing::PairingCode, SyncError> {
    let st = State::load(c)?;
    let (backend, server_url, username): (Option<String>, Option<String>, Option<String>) = c.query_row(
        "SELECT backend, server_url, username FROM sync_state WHERE id = 1",
        [],
        |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?)),
    )?;
    // Google Drive has no server URL.
    let (Some(backend), Some(username)) = (backend, username) else {
        return Err(SyncError::NotConfigured);
    };
    let server_url = server_url.unwrap_or_default();
    Ok(super::pairing::PairingCode {
        backend,
        server_url,
        username,
        folder: st.folder,
        sync_id: st.sync_id,
        key: st.key,
    })
}

/// A device removed (or to be removed) with a request to erase its data.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EraseRequest {
    pub device: Uuid,
    pub name: String,
    /// When it reported the erase (unix ms); `None` while waiting.
    pub erased_at: Option<i64>,
}

/// The erase requests this device knows about: waiting ones first, then the
/// newest erase.
pub fn erase_requests(c: &Connection) -> CoreResult<Vec<EraseRequest>> {
    Ok(c.prepare(
        "SELECT device_id, name, erased_at FROM sync_member
         WHERE erase = 1 AND (removed = 1 OR remove_pending = 1)
         ORDER BY erased_at IS NOT NULL, erased_at DESC, name",
    )?
    .query_map([], |r| Ok(EraseRequest { device: r.get(0)?, name: r.get(1)?, erased_at: r.get(2)? }))?
    .collect::<Result<_, _>>()?)
}

/// Forgets the group connection on this device (Disconnect); data stays.
pub fn disconnect(c: &Connection) -> CoreResult<()> {
    c.execute(
        "UPDATE sync_state SET backend = NULL, server_url = NULL, username = NULL, user_id = NULL, app_password = NULL,
             folder = NULL, sync_id = NULL, key_epoch = NULL, sync_key = NULL, push_watermark = 0,
             own_seq = 0, last_sync_at = NULL, last_error = NULL
         WHERE id = 1",
        [],
    )?;
    c.execute_batch("DELETE FROM sync_cursor; DELETE FROM sync_epoch; DELETE FROM sync_member;")?;
    Ok(())
}

/// Switches to a rotation's key: older keys stay for older files, removed
/// devices are marked with their cutoff. If this device pushed batches the
/// rotation's author hadn't seen, they may be unreadable to devices that only
/// have the new key, so everything is pushed again (others skip what they have).
fn adopt(c: &Connection, st: &State, r: &Rotation, key: &SecretKey) -> CoreResult<()> {
    c.execute(
        "INSERT OR REPLACE INTO sync_epoch (epoch, key) VALUES (?1, ?2)",
        params![r.epoch, &key.expose()[..]],
    )?;
    c.execute(
        "UPDATE sync_state SET key_epoch = ?1, sync_key = ?2 WHERE id = 1",
        params![r.epoch, &key.expose()[..]],
    )?;
    for device in &r.removed {
        c.execute(
            "UPDATE sync_member SET removed = 1, remove_pending = 0, removed_after = ?2, erase = ?3 WHERE device_id = ?1",
            params![device, r.cutoff.get(device).copied().unwrap_or(0), r.erase.contains(device)],
        )?;
    }
    if r.cutoff.get(&st.device).copied().unwrap_or(0) < st.own_seq {
        c.execute("UPDATE sync_state SET push_watermark = 0 WHERE id = 1", [])?;
    }
    Ok(())
}

fn set_cursor(c: &Connection, device: Uuid, seq: i64) -> CoreResult<()> {
    c.execute(
        "INSERT INTO sync_cursor(device_id, seq) VALUES (?1, ?2)
         ON CONFLICT(device_id) DO UPDATE SET seq = max(seq, excluded.seq)",
        params![device, seq],
    )?;
    Ok(())
}

/// Copies the synced state into a scratch database: no sync identity or
/// connection, no device-local settings. Tombstones are included (purged ones
/// are already gone).
fn export_snapshot(c: &Connection, work_dir: &Path) -> CoreResult<ScratchDb> {
    let scratch = ScratchDb::new(work_dir, "snapshot");
    scratch.attach(c, "snapx")?;
    let exported = (|| -> CoreResult<()> {
        c.query_row("SELECT sqlcipher_export('snapx')", [], |_| Ok(()))?;
        c.pragma_update(Some("snapx"), "user_version", storage::SCHEMA_VERSION)?;
        for t in super::LOCAL_TABLES {
            c.execute(&format!("DELETE FROM snapx.{t}"), [])?;
        }
        c.execute("DELETE FROM snapx.setting", [])?;
        Ok(())
    })();
    c.execute("DETACH DATABASE snapx", [])?;
    exported?;
    Ok(scratch)
}

struct ApplyInput<'a> {
    snapshot: Option<(&'a ScratchDb, &'a SnapMeta)>,
    batches: &'a [Batch],
    rejoin: bool,
    purge_before: i64,
    tombstone_retention_ms: i64,
}

type Push = (BTreeMap<String, Rows>, BTreeMap<String, Rows>, usize);

struct Applied {
    outcome: MergeOutcome,
    max_remote: i64,
    /// Local changes to upload, if any.
    push: Option<Push>,
    /// The push watermark once `push` is uploaded.
    watermark: i64,
}

fn apply(c: &mut Connection, st: &State, input: &ApplyInput) -> Result<Applied, SyncError> {
    c.execute("ATTACH DATABASE ':memory:' AS stage KEY ''", [])?;
    if let Some((db, _)) = input.snapshot
        && let Err(e) = db.attach(c, "snap")
    {
        let _ = c.execute("DETACH DATABASE stage", []);
        return Err(e.into());
    }
    let result = (|| {
        let tx = c.transaction()?;
        let out = apply_tx(&tx, st, input)?;
        tx.commit()?;
        Ok(out)
    })();
    let _ = c.execute("DETACH DATABASE stage", []);
    if input.snapshot.is_some() {
        let _ = c.execute("DETACH DATABASE snap", []);
    }
    result
}

fn apply_tx(tx: &Connection, st: &State, input: &ApplyInput) -> Result<Applied, SyncError> {
    tx.pragma_update(None, "defer_foreign_keys", true)?;
    tx.execute_batch(
        "CREATE TEMP TABLE IF NOT EXISTS sync_applied (tbl TEXT, k, v INTEGER, PRIMARY KEY (tbl, k, v));
         CREATE TEMP TABLE IF NOT EXISTS sync_unpushed (tbl TEXT, k, v INTEGER, PRIMARY KEY (tbl, k, v));
         DELETE FROM sync_applied; DELETE FROM sync_unpushed;",
    )?;
    for t in staged_tables() {
        tx.execute(&format!("CREATE TABLE stage.{t} AS SELECT * FROM main.{t} WHERE 0"), [])?;
    }
    let w = st.watermark;
    if input.rejoin {
        // Remember this device's unpushed rows; those that survive the merge
        // get a fresh version below, so they win over what others did meanwhile.
        for (t, k) in synced_tables() {
            tx.execute(
                &format!("INSERT OR IGNORE INTO sync_unpushed SELECT '{t}', {k}, updated_at FROM main.{t} WHERE updated_at > ?1"),
                [w],
            )?;
        }
    }

    let mut outcome = MergeOutcome::default();
    let mut max_remote = 0;
    if let Some((_, meta)) = input.snapshot {
        record_applied(tx, "snap", w)?;
        max_remote = max_remote.max(max_version(tx, "snap")?);
        // A local row the snapshot lacks, older than its tombstone retention
        // and already pushed, can only be missing because its tombstone was
        // purged: delete it too instead of resurrecting it. Only safe when the
        // snapshot includes everything this device pushed.
        if meta.covered(&st.device) >= st.own_seq {
            let cutoff = meta.created - input.tombstone_retention_ms;
            retention::hard_delete(tx, &|t, k| {
                format!("updated_at < {cutoff} AND updated_at <= {w} AND {k} NOT IN (SELECT {k} FROM snap.{t})")
            })?;
        }
        outcome.absorb(merge::merge_from(tx, "snap")?);
    }
    for batch in input.batches {
        for t in staged_tables() {
            tx.execute(&format!("DELETE FROM stage.{t}"), [])?;
        }
        load_batch(tx, batch)?;
        let newest = max_version(tx, "stage")?;
        hlc::observe(newest);
        max_remote = max_remote.max(newest);
        record_applied(tx, "stage", w)?;
        outcome.absorb(merge::merge_from(tx, "stage")?);
        set_cursor(tx, Uuid::parse_str(&batch.device).map_err(|_| SyncError::Corrupt)?, batch.seq)?;
    }
    if let Some((_, meta)) = input.snapshot {
        for (d, &seq) in &meta.covers {
            set_cursor(tx, Uuid::parse_str(d).map_err(|_| SyncError::Corrupt)?, seq)?;
        }
    }
    if input.rejoin {
        let now = hlc::now();
        for (t, k) in synced_tables() {
            tx.execute(
                &format!(
                    "UPDATE main.{t} SET updated_at = ?1 WHERE EXISTS (SELECT 1 FROM sync_unpushed u
                       WHERE u.tbl = '{t}' AND u.k = {t}.{k} AND u.v = {t}.updated_at)"
                ),
                [now],
            )?;
        }
    }
    retention::purge(tx, input.purge_before)?;

    let push = collect(tx, w)?;
    let watermark = hlc::now();
    if push.is_none() {
        tx.execute("UPDATE sync_state SET push_watermark = ?1 WHERE id = 1", [watermark])?;
    }
    Ok(Applied { outcome, max_remote, push, watermark })
}

/// Remembers the versions about to be applied, so they aren't sent back.
fn record_applied(tx: &Connection, schema: &str, w: i64) -> CoreResult<()> {
    for (t, k) in synced_tables() {
        tx.execute(
            &format!("INSERT OR IGNORE INTO sync_applied SELECT '{t}', {k}, updated_at FROM {schema}.{t} WHERE updated_at > ?1"),
            [w],
        )?;
    }
    Ok(())
}

fn max_version(tx: &Connection, schema: &str) -> CoreResult<i64> {
    let sql = synced_tables()
        .map(|(t, _)| format!("SELECT max(updated_at) AS m FROM {schema}.{t}"))
        .collect::<Vec<_>>()
        .join(" UNION ALL ");
    Ok(tx.query_row(&format!("SELECT ifnull(max(m), 0) FROM ({sql})"), [], |r| r.get(0))?)
}

struct Column {
    name: String,
    blob: bool,
    default: Option<String>,
}

fn table_info(tx: &Connection, table: &str) -> CoreResult<Vec<Column>> {
    Ok(tx
        .prepare(&format!("PRAGMA main.table_info({table})"))?
        .query_map([], |r| {
            Ok(Column { name: r.get(1)?, blob: r.get::<_, String>(2)?.eq_ignore_ascii_case("BLOB"), default: r.get(4)? })
        })?
        .collect::<Result<_, _>>()?)
}

fn to_json(v: ValueRef) -> serde_json::Value {
    match v {
        ValueRef::Null => serde_json::Value::Null,
        ValueRef::Integer(i) => i.into(),
        ValueRef::Real(f) => f.into(),
        ValueRef::Text(t) => String::from_utf8_lossy(t).into_owned().into(),
        ValueRef::Blob(b) => B64.encode(b).into(),
    }
}

fn from_json(v: &serde_json::Value, blob: bool) -> Result<Value, SyncError> {
    Ok(match v {
        serde_json::Value::Null => Value::Null,
        serde_json::Value::Number(n) => match n.as_i64() {
            Some(i) => Value::Integer(i),
            None => Value::Real(n.as_f64().ok_or(SyncError::Corrupt)?),
        },
        serde_json::Value::String(s) if blob => Value::Blob(B64.decode(s).map_err(|_| SyncError::Corrupt)?),
        serde_json::Value::String(s) => Value::Text(s.clone()),
        _ => return Err(SyncError::Corrupt),
    })
}

/// Loads a batch into the staging schema. Columns are checked against the
/// local schema; columns a batch lacks get their defaults.
fn load_batch(tx: &Connection, batch: &Batch) -> Result<(), SyncError> {
    for (table, rows) in batch.tables.iter().chain(&batch.children) {
        let Some(t) = staged_tables().find(|t| t == table) else {
            return Err(SyncError::Corrupt);
        };
        let info = table_info(tx, t)?;
        let sent: Vec<&Column> = rows
            .cols
            .iter()
            .map(|c| info.iter().find(|i| &i.name == c).ok_or(SyncError::Corrupt))
            .collect::<Result<_, _>>()?;
        let missing: Vec<&Column> = info.iter().filter(|i| !rows.cols.contains(&i.name)).collect();
        let names = sent.iter().chain(&missing).map(|c| c.name.as_str()).collect::<Vec<_>>().join(", ");
        let values = (1..=sent.len())
            .map(|i| format!("?{i}"))
            .chain(missing.iter().map(|c| c.default.clone().unwrap_or_else(|| "NULL".into())))
            .collect::<Vec<_>>()
            .join(", ");
        let mut stmt = tx.prepare(&format!("INSERT INTO stage.{t} ({names}) VALUES ({values})"))?;
        for row in &rows.rows {
            if row.len() != sent.len() {
                return Err(SyncError::Corrupt);
            }
            let vals: Vec<Value> = row.iter().zip(&sent).map(|(v, c)| from_json(v, c.blob)).collect::<Result<_, _>>()?;
            stmt.execute(rusqlite::params_from_iter(vals))?;
        }
    }
    Ok(())
}

/// Local rows changed since the push watermark, minus the versions just
/// applied, and the child rows of those records.
fn collect(tx: &Connection, w: i64) -> CoreResult<Option<Push>> {
    let mut tables = BTreeMap::new();
    let mut count = 0;
    let mut record_ids: Vec<Vec<u8>> = Vec::new();
    for (t, k) in synced_tables() {
        let cols: Vec<String> = merge::columns(tx, "main", t)?;
        let mut stmt = tx.prepare(&format!(
            "SELECT {} FROM main.{t} m WHERE m.updated_at > ?1
               AND NOT EXISTS (SELECT 1 FROM sync_applied a WHERE a.tbl = '{t}' AND a.k = m.{k} AND a.v = m.updated_at)",
            cols.iter().map(|c| format!("m.{c}")).collect::<Vec<_>>().join(", ")
        ))?;
        let key_pos = cols.iter().position(|c| c == k).expect("key column");
        let mut rows = Vec::new();
        let mut q = stmt.query([w])?;
        while let Some(r) = q.next()? {
            let row: Vec<serde_json::Value> = (0..cols.len()).map(|i| r.get_ref(i).map(to_json)).collect::<Result<_, _>>()?;
            if t == "record" {
                record_ids.push(r.get(key_pos)?);
            }
            rows.push(row);
        }
        if !rows.is_empty() {
            count += rows.len();
            tables.insert(t.to_string(), Rows { cols, rows });
        }
    }
    if count == 0 {
        return Ok(None);
    }
    let mut children = BTreeMap::new();
    for (child, parent) in CHILDREN {
        let cols = merge::columns(tx, "main", child)?;
        let mut stmt = tx.prepare(&format!("SELECT {} FROM main.{child} WHERE {parent} = ?1", cols.join(", ")))?;
        let mut rows = Vec::new();
        for id in &record_ids {
            let mut q = stmt.query([id])?;
            while let Some(r) = q.next()? {
                rows.push((0..cols.len()).map(|i| r.get_ref(i).map(to_json)).collect::<Result<Vec<_>, _>>()?);
            }
        }
        if !rows.is_empty() {
            children.insert(child.to_string(), Rows { cols, rows });
        }
    }
    Ok(Some((tables, children, count)))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::domain::record::{self, RecordInput, RecordKind};
    use crate::domain::{maintenance, settings, vehicle};
    use crate::sync::merge::assert_same_state;
    use crate::sync::remote::{Fault, MemoryStore};
    use rustykit::sync::ProtoError;

    const FOLDER: &str = "RustyBucket";

    struct Dev {
        db: Mutex<Connection>,
        dir: tempfile::TempDir,
    }

    impl Dev {
        fn new() -> Self {
            let dir = tempfile::tempdir().unwrap();
            let c = storage::open(&dir.path().join("db"), &SecretKey::generate()).unwrap();
            Self { db: Mutex::new(c), dir }
        }

        /// A device with one vehicle (and its preset maintenance types).
        fn with_data() -> (Self, String) {
            Self::with_vehicle("Car")
        }

        fn with_vehicle(name: &str) -> (Self, String) {
            let d = Self::new();
            let v = d.run(|c| vehicle::create(c, &vehicle::tests::input(name), &vehicle::tests::names()).unwrap().id);
            (d, v)
        }

        fn engine<'a>(&'a self, store: &'a MemoryStore) -> Engine<'a, Mutex<Connection>> {
            Engine::new(&self.db, store, self.dir.path())
        }

        fn run<T>(&self, f: impl FnOnce(&Connection) -> T) -> T {
            f(&self.db.lock().unwrap())
        }

        fn group(&self) -> ([u8; 16], SecretKey) {
            self.run(|c| {
                let st = State::load(c).unwrap();
                (st.sync_id, st.key)
            })
        }

        fn join(&self, store: &MemoryStore, other: &Dev, name: &str) -> SyncReport {
            let (id, key) = other.group();
            self.engine(store).join_group(name, FOLDER, id, &key).unwrap()
        }

        /// Logs a service of `vehicle` costing `amount`, covering `types`
        /// (the vehicle's first type when empty). Returns the record id.
        fn expense(&self, vehicle: &str, amount: i64, notes: &str, types: Vec<String>) -> String {
            self.run(|c| {
                let types = if types.is_empty() { vec![maintenance::list(c, vehicle).unwrap()[0].id.clone()] } else { types };
                let input = RecordInput {
                    vehicle_id: vehicle.into(),
                    kind: RecordKind::Maintenance,
                    date: "2026-01-15".into(),
                    odometer: Some(10_000),
                    cost: Some(amount),
                    notes: notes.into(),
                    type_ids: types,
                    tracking: None,
                    fuel: None,
                    expense_category: None,
                    repair: None,
                };
                record::create(c, &input).unwrap().id
            })
        }

        fn edit(&self, id: &str, amount: i64, notes: &str) {
            self.run(|c| {
                let r = record::get(c, crate::domain::parse_id(id).unwrap()).unwrap();
                let input = RecordInput { cost: Some(amount), notes: notes.into(), ..r.to_input() };
                record::update(c, id, &input).unwrap();
            });
        }

        /// The notes of a live record.
        fn description(&self, id: &str) -> Option<String> {
            self.run(|c| record::get(c, crate::domain::parse_id(id).unwrap()).ok().map(|r| r.notes))
        }

        fn row_exists(&self, id: &str) -> bool {
            self.run(|c| {
                c.query_row("SELECT count(*) FROM record WHERE id = ?1", [crate::domain::parse_id(id).unwrap()], |r| r.get::<_, i64>(0))
                    .unwrap() == 1
            })
        }
    }

    fn same(a: &Dev, b: &Dev) {
        a.run(|ca| b.run(|cb| assert_same_state(ca, cb)));
    }

    fn files(store: &MemoryStore, kind: &str) -> Vec<String> {
        store.files().into_iter().filter(|f| f.contains(&format!("/{kind}/"))).collect()
    }

    #[test]
    fn devices_converge_through_the_store() {
        let store = MemoryStore::new();
        let (a, car) = Dev::with_data();
        let x = a.expense(&car, 100, "x", vec![]);
        let y = a.expense(&car, 200, "y", vec![]);
        let first = a.engine(&store).create_group("Phone", FOLDER).unwrap();
        assert!(first.snapshot_published);
        assert!(store.files().iter().all(|f| f.starts_with(FOLDER)));

        // b joins empty and receives everything.
        let b = Dev::new();
        let joined = b.join(&store, &a, "Laptop");
        assert!(joined.snapshot_applied && !joined.snapshot_published);
        same(&a, &b);
        assert_eq!(b.run(|c| vehicle::list(c).unwrap().len()), 1);

        // Concurrent offline edits: the newer change wins, deletions included.
        b.edit(&x, 150, "x on b");
        a.run(|c| record::delete(c, &x).unwrap());
        a.edit(&y, 250, "y on a");
        b.run(|c| record::delete(c, &y).unwrap());
        let types = b.run(|c| maintenance::list(c, &car).unwrap());
        let both = vec![types[0].id.clone(), types[1].id.clone()];
        let z = b.expense(&car, 50, "z", both.clone());
        b.run(|c| settings::set_auto_lock_secs(c, 5).unwrap()); // device-local, doesn't sync
        a.run(|c| settings::set_mileage_reminder_days(c, 14).unwrap()); // so is this

        let (ea, eb) = (a.engine(&store), b.engine(&store));
        assert_eq!(ea.sync().unwrap().pushed, 2); // x and y; settings stay home
        let rb = eb.sync().unwrap();
        assert!(rb.pulled > 0 && rb.pushed > 0);
        let ra = ea.sync().unwrap();
        assert!(ra.pulled > 0);
        assert_eq!(ra.pushed, 0, "nothing new on a; received rows aren't echoed back");
        assert_eq!(eb.sync().unwrap(), SyncReport::default());
        same(&a, &b);

        assert_eq!(a.description(&x), None);
        assert_eq!(a.description(&y), None);
        // The record arrived with the types it covers.
        let mut got = a.run(|c| record::get(c, crate::domain::parse_id(&z).unwrap()).unwrap().type_ids);
        got.sort();
        let mut want = both;
        want.sort();
        assert_eq!(got, want);
        assert_eq!(a.run(|c| settings::auto_lock_secs(c).unwrap()), settings::DEFAULT_AUTO_LOCK_SECS);
        assert_eq!(b.run(|c| settings::mileage_reminder_days(c).unwrap()), settings::DEFAULT_MILEAGE_REMINDER_DAYS);

        let names: Vec<String> = ea.devices().unwrap().into_iter().map(|d| d.name).collect();
        assert_eq!(names.len(), 2);
        assert!(names.contains(&"Phone".to_string()) && names.contains(&"Laptop".to_string()));
        // Nothing readable on the server.
        for f in store.files().iter().filter(|f| !f.ends_with("meta.json")) {
            let raw = store.raw(f).unwrap();
            assert!(!raw.windows(3).any(|w| w == b"Car" || w == b"x o"), "{f}");
        }
    }

    /// With a change feed, a sync that uploads wakes the other devices, so one
    /// that brings nothing new must not upload.
    #[test]
    fn idle_syncs_upload_nothing() {
        let store = MemoryStore::new();
        let (a, car) = Dev::with_data();
        a.engine(&store).create_group("Phone", FOLDER).unwrap();
        let b = Dev::new();
        b.join(&store, &a, "Laptop");
        let (mut ea, mut eb) = (a.engine(&store), b.engine(&store));
        // Other tests move the shared clock ahead: that must not make a refresh due.
        ea.limits.device_file_interval_ms = i64::MAX;
        eb.limits.device_file_interval_ms = i64::MAX;
        ea.sync().unwrap();
        let idle = store.put_count();
        for _ in 0..3 {
            eb.sync().unwrap();
            ea.sync().unwrap();
        }
        assert_eq!(store.put_count(), idle);

        // A change is one upload, and receiving it is none.
        a.expense(&car, 100, "x", vec![]);
        assert_eq!(ea.sync().unwrap().pushed, 1);
        assert!(eb.sync().unwrap().pulled > 0);
        ea.sync().unwrap();
        assert_eq!(store.put_count(), idle + 1);

        // Later a device refreshes its "last sync".
        ea.limits = Limits::default();
        ea.skip_ahead(11 * 60_000);
        ea.sync().unwrap();
        assert_eq!(store.put_count(), idle + 2);
    }

    #[test]
    fn joining_with_data_folds_into_the_group() {
        let store = MemoryStore::new();
        let (a, car) = Dev::with_vehicle("Car");
        a.expense(&car, 100, "oil", vec![]);
        a.engine(&store).create_group("A", FOLDER).unwrap();

        // b was used on its own before, with another vehicle.
        let (b, van) = Dev::with_vehicle("Van");
        let tyres = b.expense(&van, 300, "tyres", vec![]);
        let joined = b.join(&store, &a, "B");
        assert!(joined.snapshot_applied && joined.snapshot_published);
        // The merged state went up as a snapshot, not as a huge batch.
        assert!(files(&store, "batches").is_empty(), "{:?}", files(&store, "batches"));

        let ra = a.engine(&store).sync().unwrap();
        assert!(ra.snapshot_applied, "a catches up from b's snapshot");
        same(&a, &b);
        for d in [&a, &b] {
            let mut names: Vec<String> = d.run(|c| vehicle::list(c).unwrap()).into_iter().map(|v| v.name).collect();
            names.sort();
            assert_eq!(names, ["Car", "Van"]);
            assert_eq!(d.description(&tyres).as_deref(), Some("tyres"));
        }

        // Afterwards b pushes ordinary batches, starting after its snapshot.
        b.edit(&tyres, 320, "tyres!");
        b.engine(&store).sync().unwrap();
        assert_eq!(files(&store, "batches").len(), 1);
        assert!(files(&store, "batches")[0].ends_with("0000000002.rbb"));
        let ra = a.engine(&store).sync().unwrap();
        assert!(!ra.snapshot_applied);
        assert_eq!(a.description(&tyres).as_deref(), Some("tyres!"));
    }

    #[test]
    fn failed_uploads_lose_nothing() {
        let store = MemoryStore::new();
        let (a, acc) = Dev::with_data();
        a.engine(&store).create_group("A", FOLDER).unwrap();
        let b = Dev::new();
        b.join(&store, &a, "B");
        let (ea, eb) = (a.engine(&store), b.engine(&store));

        // Offline: the error is recorded, nothing changes.
        let t = b.expense(&acc, 10, "one", vec![]);
        store.set_fault(Some(Fault::Offline));
        assert!(matches!(eb.sync(), Err(SyncError::Remote(RemoteError::Offline))));
        let err: Option<String> = b.run(|c| c.query_row("SELECT last_error FROM sync_state", [], |r| r.get(0)).unwrap());
        assert_eq!(err.as_deref(), Some("offline"));
        store.set_fault(None);

        // The upload is lost: the next cycle sends the same rows again.
        store.set_fault(Some(Fault::DropPut));
        assert!(eb.sync().is_err());
        eb.sync().unwrap();
        assert_eq!(files(&store, "batches").len(), 1);

        // The upload lands but the response is lost: a's sees it, and b's next
        // batch takes a new seq instead of replacing the one a already applied.
        b.edit(&t, 20, "two");
        store.set_fault(Some(Fault::LosePutResponse));
        assert!(eb.sync().is_err());
        ea.sync().unwrap();
        assert_eq!(a.description(&t).as_deref(), Some("two"));
        b.edit(&t, 30, "three");
        eb.sync().unwrap();
        assert_eq!(files(&store, "batches").len(), 3);
        ea.sync().unwrap();
        assert_eq!(a.description(&t).as_deref(), Some("three"));
        same(&a, &b);
        let err: Option<String> = b.run(|c| c.query_row("SELECT last_error FROM sync_state", [], |r| r.get(0)).unwrap());
        assert_eq!(err, None);
    }

    #[test]
    fn compaction_keeps_lagging_devices_whole() {
        let store = MemoryStore::new();
        let (a, acc) = Dev::with_data();
        a.engine(&store).create_group("A", FOLDER).unwrap();
        let (b, c) = (Dev::new(), Dev::new());
        b.join(&store, &a, "B");
        c.join(&store, &a, "C"); // then stays offline
        let mut ea = a.engine(&store);
        ea.limits = Limits { compact_files: 2, snapshot_interval_ms: 0, batch_retention_ms: 0, ..Limits::default() };

        let mut ids = Vec::new();
        for i in 0..8 {
            ids.push(a.expense(&acc, 10 + i, &format!("t{i}"), vec![]));
            ea.sync().unwrap();
            if i % 3 == 0 {
                b.engine(&store).sync().unwrap();
            }
        }
        let snapshots = files(&store, "snapshots").into_iter().filter(|f| f.ends_with(".rbs")).count();
        assert!(snapshots <= 3, "{:?}", files(&store, "snapshots"));
        assert!(files(&store, "batches").len() <= 3, "{:?}", files(&store, "batches"));

        // c's next batches are gone; it catches up from the newest snapshot.
        let rc = c.engine(&store).sync().unwrap();
        assert!(rc.snapshot_applied);
        b.engine(&store).sync().unwrap();
        same(&a, &c);
        same(&a, &b);
        assert_eq!(c.description(&ids[7]).as_deref(), Some("t7"));
    }

    #[test]
    fn old_tombstones_are_purged_and_stay_deleted() {
        const DAYS_91: i64 = 91 * DAY_MS;
        let store = MemoryStore::new();
        let (a, acc) = Dev::with_data();
        let x = a.expense(&acc, 100, "x", vec![]);
        let y = a.expense(&acc, 200, "y", vec![]);
        a.engine(&store).create_group("A", FOLDER).unwrap();
        let b = Dev::new();
        b.join(&store, &a, "B");
        a.run(|c| record::delete(c, &x).unwrap());
        a.engine(&store).sync().unwrap();
        b.engine(&store).sync().unwrap();
        assert!(b.row_exists(&x), "b keeps the tombstone for now");
        // b goes offline and edits y there.
        b.edit(&y, 210, "y offline");

        // 91 days later a purges the tombstone and publishes a snapshot without it.
        let mut ea = a.engine(&store);
        ea.skip_ahead(DAYS_91);
        ea.limits.compact_files = 0;
        assert!(ea.sync().unwrap().snapshot_published);
        assert!(!a.row_exists(&x));

        // b comes back after 91 days: it rejoins from the snapshot, drops the
        // purged row instead of resurrecting it, and its offline edit survives.
        let mut eb = b.engine(&store);
        eb.skip_ahead(DAYS_91);
        let rb = eb.sync().unwrap();
        assert!(rb.snapshot_applied && rb.pushed > 0);
        assert!(!b.row_exists(&x));
        ea.sync().unwrap();
        assert!(!a.row_exists(&x));
        assert_eq!(a.description(&y).as_deref(), Some("y offline"));
        same(&a, &b);
    }

    #[test]
    fn restoring_a_backup_while_syncing_ends_up_as_a_merge() {
        use crate::backup::{self, RestoreMode};
        use crate::crypto::KdfParams;
        let store = MemoryStore::new();
        let (a, acc) = Dev::with_data();
        let t = a.expense(&acc, 100, "before", vec![]);
        a.engine(&store).create_group("A", FOLDER).unwrap();
        let b = Dev::new();
        b.join(&store, &a, "B");
        let file = b.dir.path().join("b.rbbak");
        b.run(|c| backup::export(c, "backup-pass", &file, b.dir.path(), KdfParams::TEST).unwrap());
        b.edit(&t, 150, "after");
        b.engine(&store).sync().unwrap();

        // Replace brings back the old version locally...
        let mut conn = b.db.lock().unwrap();
        backup::restore(&mut conn, &file, "backup-pass", b.dir.path(), RestoreMode::Replace).unwrap();
        drop(conn);
        assert_eq!(b.description(&t).as_deref(), Some("before"));
        // ...but the next sync re-pulls the group's state, newer edits included.
        b.engine(&store).sync().unwrap();
        a.engine(&store).sync().unwrap();
        assert_eq!(b.description(&t).as_deref(), Some("after"));
        assert_eq!(a.description(&t).as_deref(), Some("after"));
        same(&a, &b);
    }

    #[test]
    fn snapshots_carry_no_secrets_or_settings() {
        let store = MemoryStore::new();
        let (a, car) = Dev::with_data();
        a.run(|c| settings::set_auto_lock_secs(c, 5).unwrap());
        a.engine(&store).create_group("A", FOLDER).unwrap();
        a.run(|c| c.execute("UPDATE sync_state SET app_password = 'secret-app-password'", []).unwrap());
        let mut ea = a.engine(&store);
        ea.limits.compact_files = 0;
        ea.limits.snapshot_interval_ms = 0;
        a.expense(&car, 10, "t", vec![]);
        assert!(ea.sync().unwrap().snapshot_published);

        let st = a.run(|c| State::load(c).unwrap());
        let listing = ea.listing(&st).unwrap();
        let (db, _) = ea.download_snapshot(&st, &st.keys(), &listing.snapshots[0]).unwrap();
        let c = db.open().unwrap();
        let n: i64 = c.query_row("SELECT count(*) FROM sync_state", [], |r| r.get(0)).unwrap();
        assert_eq!(n, 0);
        let keys: Vec<String> = c.prepare("SELECT key FROM setting").unwrap()
            .query_map([], |r| r.get(0)).unwrap().map(|r| r.unwrap()).collect();
        assert!(keys.is_empty(), "{keys:?}");
    }

    #[test]
    fn two_devices_sync_through_nextcloud() {
        crate::profile::set();
        use crate::sync::webdav::tests::nextcloud;
        let (Some((store_a, folder)), Some((store_b, _))) = (nextcloud(), nextcloud()) else {
            eprintln!("skipped: RC_NEXTCLOUD_URL not set (see tool/nextcloud.sh)");
            return;
        };
        let (a, acc) = Dev::with_data();
        let t = a.expense(&acc, 100, "bread", vec![]);
        Engine::new(&a.db, &store_a, a.dir.path()).create_group("A", &folder).unwrap();
        let b = Dev::new();
        let (id, key) = a.group();
        Engine::new(&b.db, &store_b, b.dir.path()).join_group("B", &folder, id, &key).unwrap();
        b.edit(&t, 120, "bread and milk");
        let (mut ea, eb) = (Engine::new(&a.db, &store_a, a.dir.path()), Engine::new(&b.db, &store_b, b.dir.path()));
        ea.limits.compact_files = 0;
        ea.limits.snapshot_interval_ms = 0;
        ea.limits.batch_retention_ms = 0;
        assert_eq!(eb.sync().unwrap().pushed, 1);
        let ra = ea.sync().unwrap();
        assert_eq!(ra.pulled, 1);
        assert!(ra.snapshot_published, "compaction runs against the real server too");
        eb.sync().unwrap();
        same(&a, &b);
        assert_eq!(a.description(&t).as_deref(), Some("bread and milk"));
        assert_eq!(ea.devices().unwrap().len(), 2);
        store_a.delete(&folder).unwrap();
    }

    #[test]
    fn two_devices_sync_through_rustylocker() {
        crate::profile::set();
        use crate::sync::locker::tests::locker;
        let (Some((store_a, folder)), Some((store_b, _))) = (locker(), locker()) else {
            eprintln!("skipped: RL_TEST_URL not set (see rustylocker's tool/test_server.sh)");
            return;
        };
        let (a, acc) = Dev::with_data();
        let t = a.expense(&acc, 100, "bread", vec![]);
        Engine::new(&a.db, &store_a, a.dir.path()).create_group("A", &folder).unwrap();
        let b = Dev::new();
        let (id, key) = a.group();
        Engine::new(&b.db, &store_b, b.dir.path()).join_group("B", &folder, id, &key).unwrap();
        let since = store_a.changes(None, std::time::Duration::ZERO).unwrap().cursor;
        b.edit(&t, 120, "bread and milk");
        let (mut ea, eb) = (Engine::new(&a.db, &store_a, a.dir.path()), Engine::new(&b.db, &store_b, b.dir.path()));
        ea.limits.compact_files = 0;
        ea.limits.snapshot_interval_ms = 0;
        ea.limits.batch_retention_ms = 0;
        assert_eq!(eb.sync().unwrap().pushed, 1);
        // A hears about B's upload through the change feed.
        let heard = store_a.changes(Some(since), std::time::Duration::from_secs(5)).unwrap();
        assert!(heard.folders.contains(&folder), "{heard:?}");
        let ra = ea.sync().unwrap();
        assert_eq!(ra.pulled, 1);
        assert!(ra.snapshot_published, "compaction runs against the real server too");
        eb.sync().unwrap();
        same(&a, &b);
        assert_eq!(a.description(&t).as_deref(), Some("bread and milk"));
        assert_eq!(ea.devices().unwrap().len(), 2);
        // Once both are up to date, their syncs no longer wake each other.
        let idle = Limits { device_file_interval_ms: i64::MAX, ..Limits::default() };
        let (mut ea, mut eb) = (Engine::new(&a.db, &store_a, a.dir.path()), Engine::new(&b.db, &store_b, b.dir.path()));
        ea.limits = idle.clone();
        eb.limits = idle;
        let since = store_a.changes(None, std::time::Duration::ZERO).unwrap().cursor;
        ea.sync().unwrap();
        eb.sync().unwrap();
        for store in [&store_a, &store_b] {
            assert!(!store.changes(Some(since), std::time::Duration::ZERO).unwrap().folders.contains(&folder));
        }
        store_a.delete(&folder).unwrap();
    }

    #[test]
    fn two_devices_sync_through_google_drive() {
        crate::profile::set();
        use crate::sync::gdrive::tests::drive;
        let (Some((store_a, prefix)), Some((store_b, _))) = (drive(), drive()) else {
            eprintln!("skipped: RC_GDRIVE_TEST_REFRESH_TOKEN not set (cargo run --example gdrive_login)");
            return;
        };
        let (a, acc) = Dev::with_data();
        let t = a.expense(&acc, 100, "bread", vec![]);
        Engine::new(&a.db, &store_a, a.dir.path()).create_group("A", &prefix).unwrap();
        let (b, c) = (Dev::new(), Dev::new());
        let (id, key) = a.group();
        Engine::new(&b.db, &store_b, b.dir.path()).join_group("B", &prefix, id, &key).unwrap();
        Engine::new(&c.db, &store_b, c.dir.path()).join_group("C", &prefix, id, &key).unwrap();
        b.edit(&t, 120, "bread and milk");
        let (mut ea, eb) = (Engine::new(&a.db, &store_a, a.dir.path()), Engine::new(&b.db, &store_b, b.dir.path()));
        ea.limits.compact_files = 0;
        ea.limits.snapshot_interval_ms = 0;
        ea.limits.batch_retention_ms = 0;
        assert_eq!(eb.sync().unwrap().pushed, 1);
        let ra = ea.sync().unwrap();
        assert_eq!(ra.pulled, 1);
        assert!(ra.snapshot_published, "compaction runs against Drive too");
        eb.sync().unwrap();
        same(&a, &b);
        assert_eq!(a.description(&t).as_deref(), Some("bread and milk"));
        // An idle cycle stays cheap: one listing of the group, meta.json,
        // the newest snapshot's metadata, this device's file. Each Drive
        // request takes a few hundred milliseconds.
        let n = store_b.requests.load(std::sync::atomic::Ordering::Relaxed);
        eb.sync().unwrap();
        let idle = store_b.requests.load(std::sync::atomic::Ordering::Relaxed) - n;
        assert!(idle <= 4, "{idle} requests");
        // A key rotation (put_new on Drive) removes c.
        ea.request_removal(device_id(&c), false).unwrap();
        assert!(ea.sync().unwrap().rotated);
        eb.sync().unwrap();
        assert_eq!(b.run(|c| State::load(c).unwrap().epoch), 2);
        assert!(matches!(Engine::new(&c.db, &store_b, c.dir.path()).sync(), Err(SyncError::Removed)));
        same(&a, &b);
        assert_eq!(ea.devices().unwrap().len(), 2);
        store_a.delete_tree(&prefix).unwrap();
    }

    fn device_id(d: &Dev) -> Uuid {
        d.run(|c| identity::get(c).unwrap().unwrap().device_id)
    }

    /// a starts a group with data; b and c join; everyone has seen everyone.
    fn three_devices(store: &MemoryStore) -> (Dev, Dev, Dev, String, String) {
        let (a, acc) = Dev::with_data();
        let before = a.expense(&acc, 100, "before", vec![]);
        a.engine(store).create_group("A", FOLDER).unwrap();
        let (b, c) = (Dev::new(), Dev::new());
        b.join(store, &a, "B");
        c.join(store, &a, "C");
        for d in [&a, &b, &c] {
            d.engine(store).sync().unwrap();
        }
        (a, b, c, acc, before)
    }

    #[test]
    fn a_removed_device_loses_access_and_the_rest_carry_on() {
        let store = MemoryStore::new();
        let (a, b, c, acc, before) = three_devices(&store);
        let c_id = device_id(&c);
        let ea = a.engine(&store);
        ea.request_removal(c_id, false).unwrap();
        assert!(matches!(ea.request_removal(device_id(&a), false), Err(SyncError::Core(CoreError::NotFound))));
        let r = ea.sync().unwrap();
        assert!(r.rotated);
        assert!(store.raw(&format!("{}/keys/e000002.rcr", a.run(|c| State::load(c).unwrap()).path("").trim_end_matches('/'))).is_some());
        let names: Vec<String> = ea.devices().unwrap().into_iter().map(|d| d.name).collect();
        assert!(!names.contains(&"C".to_string()), "{names:?}");

        // b moves to the new key on its next sync; c finds out it was removed.
        b.engine(&store).sync().unwrap();
        assert_eq!(b.run(|c| State::load(c).unwrap().epoch), 2);
        assert!(matches!(c.engine(&store).sync(), Err(SyncError::Removed)));
        let err: Option<String> = c.run(|c| c.query_row("SELECT last_error FROM sync_state", [], |r| r.get(0)).unwrap());
        assert_eq!(err.as_deref(), Some("removed"));

        // New data is out of c's reach.
        let t = a.expense(&acc, 300, "after removal", vec![]);
        ea.sync().unwrap();
        let st_a = a.run(|c| State::load(c).unwrap());
        let newest = files(&store, "batches").into_iter().filter(|f| f.contains(&st_a.device.to_string())).max().unwrap();
        let c_keys = c.run(|c| State::load(c).unwrap()).keys();
        let rel = newest.split_once(&format!("{}/", hex(&st_a.sync_id))).unwrap().1.to_string();
        assert!(matches!(c_keys.open(Kind::Batch, &rel, &store.raw(&newest).unwrap()), Err(ProtoError::UnknownEpoch)));

        // If c still reaches the server, what it writes with the old key is
        // ignored: here a real, newer edit of a shared record.
        c.edit(&before, 1, "changed by the removed device");
        let st_c = c.run(|c| State::load(c).unwrap());
        let (tables, children, _) = c.run(|conn| {
            conn.execute_batch("CREATE TEMP TABLE IF NOT EXISTS sync_applied (tbl TEXT, k, v INTEGER)").unwrap();
            collect(conn, st_c.watermark).unwrap().unwrap()
        });
        let seq = st_c.own_seq + 1;
        let forged = Batch { device: st_c.device.to_string(), seq, schema: storage::SCHEMA_VERSION, tables, children };
        let rel = format!("batches/{}/{seq:010}.rbb", st_c.device);
        store.ensure_dir(&st_c.path(&format!("batches/{}", st_c.device))).unwrap();
        let packed = miniz_oxide::deflate::compress_to_vec(&serde_json::to_vec(&forged).unwrap(), 6);
        store.put(&st_c.path(&rel), &st_c.keys().seal(Kind::Batch, &rel, &packed)).unwrap();
        b.engine(&store).sync().unwrap();
        assert_eq!(b.description(&t).as_deref(), Some("after removal"));
        assert_eq!(b.description(&before).as_deref(), Some("before"));
        same(&a, &b);

        // A device joining now gets the current key from the code and everything.
        let d = Dev::new();
        d.join(&store, &a, "D");
        same(&a, &d);
    }

    #[test]
    fn a_device_removed_with_erase_reports_it_before_erasing() {
        let store = MemoryStore::new();
        let (a, b, c, _, _) = three_devices(&store);
        let c_id = device_id(&c);
        let ea = a.engine(&store);
        ea.request_removal(c_id, true).unwrap();
        let waiting = vec![EraseRequest { device: c_id, name: "C".into(), erased_at: None }];
        assert_eq!(a.run(|c| erase_requests(c).unwrap()), waiting);
        assert!(ea.sync().unwrap().rotated);
        b.engine(&store).sync().unwrap();
        assert_eq!(a.run(|c| erase_requests(c).unwrap()), waiting);
        assert_eq!(b.run(|c| erase_requests(c).unwrap()), waiting);

        // A report signed by someone else (b, at c's path) doesn't count.
        let st_b = b.run(|c| State::load(c).unwrap());
        let forged = Erased { sync_id: hex(&st_b.sync_id), device: c_id, erased_at: 1 };
        let b_keys = b.run(|c| identity::keys(c).unwrap().unwrap());
        store.put(&st_b.path(&rotation::erased_path(c_id)), &forged.sign(&b_keys.signing)).unwrap();
        ea.sync().unwrap();
        assert_eq!(a.run(|c| erase_requests(c).unwrap()), waiting);

        // c learns it was removed, reports the erase and tells the caller who asked.
        let before = hlc::now();
        assert!(matches!(c.engine(&store).sync(), Err(SyncError::Erase { by }) if by == "A"));
        for dev in [&a, &b] {
            dev.engine(&store).sync().unwrap();
            let r = dev.run(|c| erase_requests(c).unwrap());
            assert_eq!(r.len(), 1);
            assert!(r[0].erased_at.is_some_and(|t| t >= before), "{r:?}");
        }
    }

    #[test]
    fn an_erase_request_is_found_after_several_rotations() {
        let store = MemoryStore::new();
        let (a, b, c, _, _) = three_devices(&store);
        let d = Dev::new();
        d.join(&store, &a, "D");
        for dev in [&a, &b, &c] {
            dev.engine(&store).sync().unwrap();
        }
        // While c is offline, a removes d (no erase), then b removes c with erase.
        a.engine(&store).request_removal(device_id(&d), false).unwrap();
        assert!(a.engine(&store).sync().unwrap().rotated);
        b.engine(&store).sync().unwrap();
        b.engine(&store).request_removal(device_id(&c), true).unwrap();
        assert!(b.engine(&store).sync().unwrap().rotated);
        assert!(matches!(c.engine(&store).sync(), Err(SyncError::Erase { by }) if by == "B"));
        assert!(matches!(d.engine(&store).sync(), Err(SyncError::Removed)));
        let st = d.run(|c| State::load(c).unwrap());
        assert!(store.raw(&st.path(&rotation::erased_path(device_id(&d)))).is_none());
        // Not asked to erase: no erase request shows for d.
        a.engine(&store).sync().unwrap();
        let names: Vec<String> = a.run(|c| erase_requests(c).unwrap()).into_iter().map(|r| r.name).collect();
        assert_eq!(names, ["C"]);
    }

    #[test]
    fn concurrent_removals_settle_on_one_rotation() {
        let store = MemoryStore::new();
        let (a, b, c, _, _) = three_devices(&store);
        let c_id = device_id(&c);
        a.engine(&store).request_removal(c_id, false).unwrap();
        b.engine(&store).request_removal(c_id, false).unwrap();
        assert!(a.engine(&store).sync().unwrap().rotated);
        // b decided to rotate before it saw a's rotation: the server keeps only one.
        let st_b = b.run(|c| State::load(c).unwrap());
        assert!(!b.engine(&store).rotate_pending(&st_b, &st_b.cursors).unwrap());
        assert!(!store.files().iter().any(|f| f.contains(&format!("e000002/{}", st_b.device))));
        // Its next sync adopts a's rotation; c is gone, so nothing is left to do.
        let r = b.engine(&store).sync().unwrap();
        assert!(!r.rotated);
        assert_eq!(b.run(|c| State::load(c).unwrap().epoch), 2);
        same(&a, &b);
        assert!(matches!(c.engine(&store).sync(), Err(SyncError::Removed)));
    }

    #[test]
    fn a_rotation_that_lost_a_race_on_drive_is_rolled_back() {
        let store = MemoryStore::new();
        let (a, b, c, acc, _) = three_devices(&store);
        let d = Dev::new();
        d.join(&store, &a, "D");
        for dev in [&a, &b, &c] {
            dev.engine(&store).sync().unwrap();
        }
        // b removes c; a, not seeing b's record yet (Drive's listing lagged),
        // removes d and believes it won the same epoch.
        b.engine(&store).request_removal(device_id(&c), false).unwrap();
        a.engine(&store).request_removal(device_id(&d), true).unwrap();
        let st_a = a.run(|c| State::load(c).unwrap());
        assert!(b.engine(&store).sync().unwrap().rotated);
        store.set_blind_create(true);
        assert!(a.engine(&store).rotate_pending(&st_a, &st_a.cursors).unwrap());
        // a wrote meta.json and a snapshot under its own key: b can't read them.
        assert!(matches!(b.engine(&store).sync(), Err(SyncError::WrongKey)));

        // a's next sync notices, rolls back to b's key, sends everything again
        // and then repeats its removal of d on top of b's rotation.
        let t = a.expense(&acc, 55, "a, after losing", vec![]);
        let r = a.engine(&store).sync().unwrap();
        assert!(r.snapshot_published && r.rotated);
        assert_eq!(a.run(|c| State::load(c).unwrap().epoch), 3);
        assert!(!store.files().iter().any(|f| f.contains(&format!("e000002/{}", sa_device(&a)))));
        b.engine(&store).sync().unwrap();
        assert_eq!(b.run(|c| State::load(c).unwrap().epoch), 3);
        assert_eq!(b.description(&t).as_deref(), Some("a, after losing"));
        same(&a, &b);
        assert!(matches!(c.engine(&store).sync(), Err(SyncError::Removed)));
        // a's request to erase d survived the roll-back.
        assert!(matches!(d.engine(&store).sync(), Err(SyncError::Erase { by }) if by == "A"));
        // A device joining now reads everything.
        let e = Dev::new();
        e.join(&store, &a, "E");
        same(&a, &e);
    }

    fn sa_device(d: &Dev) -> Uuid {
        d.run(|c| State::load(c).unwrap().device)
    }

    #[test]
    fn a_device_that_missed_the_rotation_sends_its_changes_again() {
        let store = MemoryStore::new();
        let (a, b, c, acc, _) = three_devices(&store);
        // b pushes under the old key right before a rotates without having seen it.
        let st_a = a.run(|c| State::load(c).unwrap());
        let t = b.expense(&acc, 70, "from b, just in time", vec![]);
        b.engine(&store).sync().unwrap();
        a.engine(&store).request_removal(device_id(&c), false).unwrap();
        assert!(a.engine(&store).rotate_pending(&st_a, &st_a.cursors).unwrap());

        // A device joining now has only the new key: it can't read that batch...
        let d = Dev::new();
        d.join(&store, &a, "D");
        assert_eq!(d.description(&t), None);
        // ...until b adopts the rotation and sends its changes again.
        b.engine(&store).sync().unwrap();
        d.engine(&store).sync().unwrap();
        assert_eq!(d.description(&t).as_deref(), Some("from b, just in time"));
        a.engine(&store).sync().unwrap();
        same(&a, &d);
        same(&b, &d);
    }

    #[test]
    fn refuses_wrong_keys_damage_and_newer_formats() {
        let store = MemoryStore::new();
        let (a, acc) = Dev::with_data();
        a.engine(&store).create_group("A", FOLDER).unwrap();
        let (id, key) = a.group();

        let b = Dev::new();
        let wrong = b.engine(&store).join_group("B", FOLDER, id, &SecretKey::generate());
        assert!(matches!(wrong, Err(SyncError::WrongKey)));
        assert!(matches!(b.engine(&store).sync(), Err(SyncError::NotConfigured)));
        assert!(matches!(b.engine(&store).join_group("B", FOLDER, [9; 16], &key), Err(SyncError::GroupMissing)));
        b.join(&store, &a, "B");

        // A damaged batch stops sync instead of applying garbage.
        a.expense(&acc, 10, "t", vec![]);
        a.engine(&store).sync().unwrap();
        let batch = files(&store, "batches").pop().unwrap();
        let good = store.raw(&batch).unwrap();
        let mut bad = good.clone();
        bad[40] ^= 1;
        store.set_raw(&batch, bad);
        assert!(matches!(b.engine(&store).sync(), Err(SyncError::Corrupt)));
        store.set_raw(&batch, good);
        b.engine(&store).sync().unwrap();

        // A batch from a newer app version asks for an update.
        let st = a.run(|c| State::load(c).unwrap());
        let newer = Batch {
            device: st.device.to_string(), seq: st.own_seq + 1, schema: storage::SCHEMA_VERSION + 1,
            tables: BTreeMap::new(), children: BTreeMap::new(),
        };
        let rel = format!("batches/{}/{:010}.rbb", st.device, st.own_seq + 1);
        let packed = miniz_oxide::deflate::compress_to_vec(&serde_json::to_vec(&newer).unwrap(), 6);
        store.put(&st.path(&rel), &st.keys().seal(Kind::Batch, &rel, &packed)).unwrap();
        assert!(matches!(b.engine(&store).sync(), Err(SyncError::UpdateRequired)));
    }
}
