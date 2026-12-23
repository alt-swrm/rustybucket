//! Sync for the UI (ported from RustyCoin): connect a Nextcloud, RustyLocker or
//! Google Drive account, start or join a group, sync, pair devices. Network calls run
//! without holding the database: the engine locks it only for short steps.

use std::fs;
use std::path::PathBuf;
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

use rusqlite::{Connection, OptionalExtension, params};
use zeroize::Zeroizing;

use super::vault::{with_db, with_tx, with_vault, with_vault_as};
use crate::error::{CoreError, CoreResult};
use crate::sync::engine::{self, Database, Engine, SyncReport};
use crate::sync::gdrive::{self, Auth, GDrive};
use crate::sync::locker::{self, Locker};
use crate::sync::pairing::PairingCode;
use crate::sync::remote::{RemoteError, RemoteStore};
use crate::sync::webdav::{self, WebDav};
use crate::sync::{SyncError, identity};

/// Where groups live in the user's Nextcloud files, and this app's namespace on
/// a RustyLocker. On Google Drive the app's space is hidden, so groups sit at
/// its top.
const FOLDER: &str = "RustyBucket";

/// Google Drive on Android: the access token Play Services handed out last
/// (memory only; Play Services keeps the grant).
static GOOGLE_TOKEN: Mutex<Option<Zeroizing<String>>> = Mutex::new(None);

/// A desktop Google sign-in waiting for the browser.
static GOOGLE_LOGIN: Mutex<Option<gdrive::LoginFlow>> = Mutex::new(None);
static GOOGLE_LOGIN_CANCEL: AtomicBool = AtomicBool::new(false);

/// Set by [`sync_google_connect_refresh_token`] (tests): Disconnect must not
/// revoke that token, other test runs still use it.
static TEST_LOGIN: AtomicBool = AtomicBool::new(false);

/// One sync at a time (Sync now, timers and edits can overlap).
static SYNC_LOCK: Mutex<()> = Mutex::new(());

/// The engine's view of the unlocked vault.
#[flutter_rust_bridge::frb(ignore)]
struct Session;

impl Database for Session {
    fn with<T, E: From<CoreError>>(&self, f: impl FnOnce(&mut Connection) -> Result<T, E>) -> Result<T, E> {
        with_vault_as(|v| f(v.conn_mut()))
    }
}

pub struct SyncStatus {
    /// This device's name in the group (set when connecting).
    pub device_name: Option<String>,
    /// An account is connected.
    pub connected: bool,
    /// `webdav` (Nextcloud), `locker` (RustyLocker) or `gdrive` when connected.
    pub backend: Option<String>,
    /// Nextcloud and RustyLocker.
    pub server_url: Option<String>,
    /// Nextcloud or RustyLocker login, or the Google account's email.
    pub login: Option<String>,
    /// Google Drive with tokens from the platform (Android's Play Services):
    /// hand one over with [`sync_set_google_token`] before syncing.
    pub google_platform_token: bool,
    /// This device belongs to a sync group.
    pub in_group: bool,
    /// Unix ms of the last successful sync.
    pub last_sync_at: Option<i64>,
    /// Error code of the last failed sync, cleared by a successful one.
    pub last_error: Option<String>,
}

pub struct SyncResult {
    pub pulled: u32,
    pub pushed: u32,
    /// How far another device's clock is ahead of this one (ms), when that is
    /// more than a day; 0 otherwise.
    pub clock_ahead_ms: i64,
}

impl From<SyncReport> for SyncResult {
    fn from(r: SyncReport) -> Self {
        Self { pulled: r.pulled as u32, pushed: r.pushed as u32, clock_ahead_ms: r.clock_ahead_ms }
    }
}

/// A started Nextcloud browser login.
pub struct SyncLoginFlow {
    /// Open this in the browser.
    pub login_url: String,
    pub poll_endpoint: String,
    pub poll_token: String,
}

/// Answer of [`sync_wait_for_changes`].
pub struct SyncChanges {
    /// Pass as `since` next time.
    pub cursor: i64,
    /// Another device changed this app's data: sync now.
    pub changed: bool,
}

/// What a pairing code points at, shown before joining.
pub struct PairingInfo {
    /// `webdav`, `locker` or `gdrive`.
    pub backend: String,
    /// Empty for Google Drive.
    pub server_url: String,
    /// Nextcloud login, or the Google account's email.
    pub login: String,
}

/// A device removed with a request to erase its data.
pub struct SyncEraseRequest {
    pub id: String,
    pub name: String,
    /// When it erased its data (unix ms); `None` while waiting for it.
    pub erased_at: Option<i64>,
}

/// Erased devices stay listed this long.
const ERASED_SHOWN_MS: i64 = 30 * 86_400_000;

pub struct SyncDevice {
    pub id: String,
    pub name: String,
    pub platform: String,
    /// Unix ms.
    pub last_sync: i64,
    pub is_this_device: bool,
}

#[flutter_rust_bridge::frb(ignore)]
enum Login {
    Nextcloud { server_url: String, login: String, user_id: String, app_password: String },
    /// `token` is this device's own, from signing in once.
    Locker { server_url: String, username: String, token: Zeroizing<String> },
    /// `refresh_token` on desktop; on Android tokens come from Play Services.
    Google { email: String, refresh_token: Option<Zeroizing<String>> },
}

fn stored_login(c: &Connection) -> CoreResult<Option<Login>> {
    type Row = (Option<String>, Option<String>, Option<String>, Option<String>, Option<String>);
    let row: Option<Row> = c
        .query_row("SELECT backend, server_url, username, user_id, app_password FROM sync_state WHERE id = 1", [], |r| {
            Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?))
        })
        .optional()?;
    Ok(match row {
        Some((Some(b), _, Some(email), _, refresh)) if b == "gdrive" => {
            Some(Login::Google { email, refresh_token: refresh.map(Zeroizing::new) })
        }
        Some((Some(b), Some(server_url), Some(username), _, Some(token))) if b == "locker" => {
            Some(Login::Locker { server_url, username, token: Zeroizing::new(token) })
        }
        Some((_, Some(server_url), Some(login), user_id, Some(app_password))) => Some(Login::Nextcloud {
            user_id: user_id.unwrap_or_else(|| login.clone()),
            server_url,
            login,
            app_password,
        }),
        _ => None,
    })
}

fn store(a: &Login) -> Result<Box<dyn RemoteStore>, SyncError> {
    Ok(match a {
        Login::Nextcloud { server_url, login, user_id, app_password } => {
            Box::new(WebDav::new(server_url, user_id, login, app_password)?)
        }
        Login::Locker { server_url, token, .. } => Box::new(Locker::new(server_url, token)?),
        Login::Google { refresh_token: Some(refresh_token), .. } => {
            let client = gdrive::desktop_client().ok_or(SyncError::NotConfigured)?;
            Box::new(GDrive::new(Auth::Refresh { client, refresh_token: refresh_token.clone() }))
        }
        Login::Google { refresh_token: None, .. } => {
            let token = GOOGLE_TOKEN.lock().unwrap().clone().ok_or(RemoteError::TokenExpired)?;
            Box::new(GDrive::new(Auth::Token(token)))
        }
    })
}

/// The folder groups go in on this account's storage.
fn folder(a: &Login) -> &'static str {
    match a {
        Login::Nextcloud { .. } | Login::Locker { .. } => FOLDER,
        Login::Google { .. } => "",
    }
}

/// Scratch space for snapshots, next to the vault; leftovers of an
/// interrupted sync (encrypted under keys that are gone) are removed.
fn work_dir() -> CoreResult<PathBuf> {
    let dir = with_vault(|v| Ok(v.dir().join("sync-tmp")))?;
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir)?;
    Ok(dir)
}

/// Runs `f` with an engine for the connected account, one sync at a time.
fn with_engine<T>(f: impl FnOnce(&Engine<Session>) -> Result<T, SyncError>) -> CoreResult<T> {
    let _guard = SYNC_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    let login = with_db(stored_login)?.ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    let store = store(&login).map_err(CoreError::from)?;
    let work = work_dir()?;
    let result = f(&Engine::new(&Session, store.as_ref(), &work));
    let _ = fs::remove_dir_all(&work);
    if let Err(SyncError::Erase { by }) = &result {
        super::vault::erase_open_vault(by)?;
    }
    Ok(result?)
}

pub fn sync_status() -> CoreResult<SyncStatus> {
    with_db(|c| {
        type Row =
            (Option<String>, Option<String>, Option<String>, Option<String>, Option<Vec<u8>>, Option<i64>, Option<String>);
        let row: Option<Row> = c
            .query_row(
                "SELECT device_name, backend, server_url, username, sync_id, last_sync_at, last_error
                 FROM sync_state WHERE id = 1",
                [],
                |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?, r.get(4)?, r.get(5)?, r.get(6)?)),
            )
            .optional()?;
        let login = stored_login(c)?;
        let connected = login.is_some();
        let google_platform_token = matches!(login, Some(Login::Google { refresh_token: None, .. }));
        Ok(match row {
            Some((device_name, backend, server_url, login, sync_id, last_sync_at, last_error)) => SyncStatus {
                device_name,
                connected,
                backend: backend.filter(|_| connected),
                google_platform_token,
                server_url,
                login,
                in_group: connected && sync_id.is_some(),
                last_sync_at,
                last_error,
            },
            None => SyncStatus {
                device_name: None,
                connected: false,
                backend: None,
                google_platform_token: false,
                server_url: None,
                login: None,
                in_group: false,
                last_sync_at: None,
                last_error: None,
            },
        })
    })
}

/// Starts a browser login; `device_name` names the app password in
/// Nextcloud → Security (`RustyBucket (<device>)`).
pub fn sync_login_start(server_url: String, device_name: String) -> CoreResult<SyncLoginFlow> {
    let flow = webdav::login_flow_start(&server_url, &format!("RustyBucket ({})", device_name.trim()))
        .map_err(|e| CoreError::from(SyncError::from(e)))?;
    Ok(SyncLoginFlow { login_url: flow.login_url, poll_endpoint: flow.poll_endpoint, poll_token: flow.poll_token })
}

/// Checks whether the browser login finished; if so, connects the account
/// and returns true.
pub fn sync_login_poll(flow: SyncLoginFlow, device_name: String) -> CoreResult<bool> {
    let flow = webdav::LoginFlow {
        login_url: flow.login_url,
        poll_endpoint: flow.poll_endpoint,
        poll_token: flow.poll_token,
    };
    match webdav::login_flow_poll(&flow).map_err(|e| CoreError::from(SyncError::from(e)))? {
        None => Ok(false),
        Some(c) => {
            sync_connect_manual(c.server_url, c.login, c.app_password, device_name)?;
            Ok(true)
        }
    }
}

/// Connects with a login and an app password typed in by the user.
pub fn sync_connect_manual(server_url: String, login: String, app_password: String, device_name: String)
    -> CoreResult<()> {
    let err = |e| CoreError::from(SyncError::from(e));
    let server_url = webdav::normalize_server_url(&server_url).map_err(err)?;
    let (login, app_password) = (login.trim().to_string(), app_password.trim().to_string());
    let user_id = webdav::fetch_user_id(&server_url, &login, &app_password).map_err(err)?;
    WebDav::new(&server_url, &user_id, &login, &app_password).map_err(err)?.check().map_err(err)?;
    connect(&device_name, "webdav", Some(&server_url), &login, Some(&user_id), Some(&app_password))
}

/// Signs in to a RustyLocker with the account's username and password. Only
/// the device token it hands out is kept; the server lists the device as
/// `RustyBucket on <device>`.
pub fn sync_locker_connect(server_url: String, username: String, password: String, device_name: String)
    -> CoreResult<()> {
    let err = |e| CoreError::from(SyncError::from(e));
    let server_url = webdav::normalize_server_url(&server_url).map_err(err)?;
    let username = username.trim().to_lowercase();
    let label = format!("RustyBucket on {}", device_name.trim());
    let token = locker::sign_in(&server_url, &username, &password, &label).map_err(err)?;
    Locker::new(&server_url, &token).map_err(err)?.check().map_err(err)?;
    connect(&device_name, "locker", Some(&server_url), &username, None, Some(&token))
}

/// RustyLocker only: waits up to 50 s for another device to change this app's
/// data. With `since: None` it answers at once with the cursor to wait from.
/// Doesn't block syncing meanwhile.
pub fn sync_wait_for_changes(since: Option<i64>) -> CoreResult<SyncChanges> {
    let err = |e| CoreError::from(SyncError::from(e));
    let Some(Login::Locker { server_url, token, .. }) = with_db(stored_login)? else {
        return Err(CoreError::Sync { code: SyncError::NotConfigured.code().into() });
    };
    let c = Locker::new(&server_url, &token).map_err(err)?.changes(since, locker::MAX_CHANGES_WAIT).map_err(err)?;
    Ok(SyncChanges { cursor: c.cursor, changed: c.folders.iter().any(|f| f == FOLDER) })
}

/// Stores a connected account; a new account starts without a group.
fn connect(device_name: &str, backend: &str, server_url: Option<&str>, login: &str, user_id: Option<&str>,
    secret: Option<&str>) -> CoreResult<()> {
    with_tx(|tx| {
        identity::ensure(tx, device_name)?;
        identity::rename(tx, device_name)?;
        engine::disconnect(tx)?;
        tx.execute(
            "UPDATE sync_state SET backend = ?1, server_url = ?2, username = ?3, user_id = ?4, app_password = ?5
             WHERE id = 1",
            params![backend, server_url, login, user_id, secret],
        )?;
        Ok(())
    })
}

/// Whether this build can sign in to Google Drive in the browser (desktop:
/// it was built with an OAuth client). Android asks Play Services instead.
#[flutter_rust_bridge::frb(sync)]
pub fn sync_google_desktop_available() -> bool {
    gdrive::desktop_client().is_some()
}

/// Starts a desktop Google sign-in and returns the page to open in the
/// browser. `login_hint` preselects the account (joining from a code).
pub fn sync_google_login_start(login_hint: Option<String>) -> CoreResult<String> {
    let client = gdrive::desktop_client().ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    let flow = gdrive::login_start(client, login_hint.as_deref()).map_err(|e| CoreError::from(SyncError::from(e)))?;
    let url = flow.auth_url.clone();
    GOOGLE_LOGIN_CANCEL.store(false, Ordering::Relaxed);
    *GOOGLE_LOGIN.lock().unwrap() = Some(flow);
    Ok(url)
}

/// Waits (up to 5 minutes) for the browser sign-in started by
/// [`sync_google_login_start`] and connects the account. `done_text` is shown
/// in the browser tab afterwards. Returns the account's email.
pub fn sync_google_login_finish(device_name: String, done_text: String) -> CoreResult<String> {
    let err = |e| CoreError::from(SyncError::from(e));
    let client = gdrive::desktop_client().ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    let flow = GOOGLE_LOGIN.lock().unwrap().take().ok_or(CoreError::Sync { code: "cancelled".into() })?;
    let tokens = gdrive::login_finish(client, flow, Duration::from_secs(300), &GOOGLE_LOGIN_CANCEL, &done_text)
        .map_err(err)?;
    let email = GDrive::new(Auth::Token(tokens.access_token)).account_email().map_err(err)?;
    connect_google(&device_name, &email, Some(&tokens.refresh_token))?;
    Ok(email)
}

/// Stores a Google sign-in. Signing in again to the connected account (its
/// access was revoked, or the token expired) keeps the group.
fn connect_google(device_name: &str, email: &str, refresh_token: Option<&str>) -> CoreResult<()> {
    if let Some(Login::Google { email: current, .. }) = with_db(stored_login)?
        && current.eq_ignore_ascii_case(email)
    {
        return with_tx(|tx| {
            tx.execute("UPDATE sync_state SET app_password = ?1, last_error = NULL WHERE id = 1", [refresh_token])?;
            Ok(())
        });
    }
    connect(device_name, "gdrive", None, email, None, refresh_token)
}

/// Debug builds only (UI tests): connects Google Drive with a refresh token
/// instead of the browser.
pub fn sync_google_connect_refresh_token(refresh_token: String, device_name: String) -> CoreResult<String> {
    if !cfg!(debug_assertions) {
        return Err(CoreError::Sync { code: SyncError::NotConfigured.code().into() });
    }
    let client = gdrive::desktop_client().ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    let store = GDrive::new(Auth::Refresh { client, refresh_token: Zeroizing::new(refresh_token.clone()) });
    let email = store.account_email().map_err(|e| CoreError::from(SyncError::from(e)))?;
    connect_google(&device_name, &email, Some(&refresh_token))?;
    TEST_LOGIN.store(true, Ordering::Relaxed);
    Ok(email)
}

/// Debug builds only (UI tests): deletes the group's files from Google Drive.
pub fn sync_debug_delete_remote() -> CoreResult<()> {
    if !cfg!(debug_assertions) {
        return Err(CoreError::Sync { code: SyncError::NotConfigured.code().into() });
    }
    let login = with_db(stored_login)?.ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    let sync_id: Option<Vec<u8>> = with_db(|c| Ok(c.query_row("SELECT sync_id FROM sync_state WHERE id = 1", [], |r| r.get(0))?))?;
    let (Login::Google { refresh_token: Some(refresh_token), .. }, Some(sync_id)) = (login, sync_id) else {
        return Err(CoreError::Sync { code: SyncError::NotConfigured.code().into() });
    };
    let client = gdrive::desktop_client().ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    let group: String = sync_id.iter().map(|b| format!("{b:02x}")).collect();
    GDrive::new(Auth::Refresh { client, refresh_token })
        .delete_tree(&group)
        .map_err(|e| CoreError::from(SyncError::from(e)))
}

/// Stops waiting for a desktop Google sign-in.
#[flutter_rust_bridge::frb(sync)]
pub fn sync_google_login_cancel() {
    GOOGLE_LOGIN_CANCEL.store(true, Ordering::Relaxed);
}

/// Hands over a Google access token from Play Services (Android). Called
/// before each sync; a sync that needs a newer one fails with `token_expired`.
#[flutter_rust_bridge::frb(sync)]
pub fn sync_set_google_token(access_token: String) {
    *GOOGLE_TOKEN.lock().unwrap() = Some(Zeroizing::new(access_token));
}

/// Connects Google Drive with a Play Services token (Android). Returns the
/// account's email.
pub fn sync_google_connect_token(access_token: String, device_name: String) -> CoreResult<String> {
    sync_set_google_token(access_token.clone());
    let email = GDrive::new(Auth::Token(Zeroizing::new(access_token)))
        .account_email()
        .map_err(|e| CoreError::from(SyncError::from(e)))?;
    connect_google(&device_name, &email, None)?;
    Ok(email)
}

/// Starts a new sync group with this device's data.
pub fn sync_create_group() -> CoreResult<SyncResult> {
    let name = device_name()?;
    let login = with_db(stored_login)?.ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    with_engine(|e| e.create_group(&name, folder(&login))).map(Into::into)
}

fn device_name() -> CoreResult<String> {
    with_db(identity::get)?
        .map(|i| i.name)
        .ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })
}

/// Validates a scanned or pasted pairing code and says where it points.
#[flutter_rust_bridge::frb(sync)]
pub fn sync_pairing_info(code: String) -> CoreResult<PairingInfo> {
    let p = PairingCode::parse(&code).map_err(SyncError::from)?;
    Ok(PairingInfo { backend: p.backend, server_url: p.server_url, login: p.username })
}

/// Joins the group from a pairing code. The connected account must be the
/// one the code came from.
pub fn sync_join(code: String) -> CoreResult<SyncResult> {
    let p = PairingCode::parse(&code).map_err(SyncError::from)?;
    let login = with_db(stored_login)?.ok_or(CoreError::Sync { code: SyncError::NotConfigured.code().into() })?;
    match &login {
        Login::Nextcloud { server_url, .. } => {
            if p.backend != "webdav" {
                return Err(CoreError::Sync { code: "wrong_storage".into() });
            }
            if webdav::normalize_server_url(&p.server_url).ok().as_deref() != Some(server_url.as_str()) {
                return Err(CoreError::Sync { code: "wrong_server".into() });
            }
        }
        Login::Locker { server_url, username, .. } => {
            if p.backend != "locker" {
                return Err(CoreError::Sync { code: "wrong_storage".into() });
            }
            if webdav::normalize_server_url(&p.server_url).ok().as_deref() != Some(server_url.as_str()) {
                return Err(CoreError::Sync { code: "wrong_server".into() });
            }
            if !p.username.eq_ignore_ascii_case(username) {
                return Err(CoreError::Sync { code: "wrong_account".into() });
            }
        }
        Login::Google { email, .. } => {
            if p.backend != "gdrive" {
                return Err(CoreError::Sync { code: "wrong_storage".into() });
            }
            if !p.username.eq_ignore_ascii_case(email) {
                return Err(CoreError::Sync { code: "wrong_account".into() });
            }
        }
    }
    let name = device_name()?;
    Ok(with_engine(|e| e.join_group(&name, &p.folder, p.sync_id, &p.key))?.into())
}

/// Downloads and uploads changes now.
pub fn sync_now() -> CoreResult<SyncResult> {
    with_engine(|e| e.sync()).map(Into::into)
}

/// The code another device scans to join. Gives full access to the data.
pub fn sync_pairing_code() -> CoreResult<String> {
    with_db(|c| Ok(engine::pairing_code(c)?.encode().to_string()))
}

pub fn sync_devices() -> CoreResult<Vec<SyncDevice>> {
    let me = with_db(identity::get)?.map(|i| i.device_id.to_string());
    let mut list: Vec<SyncDevice> = with_engine(|e| e.devices())?
        .into_iter()
        .map(|d| SyncDevice {
            is_this_device: me.as_deref() == Some(d.id.as_str()),
            id: d.id,
            name: d.name,
            platform: d.platform,
            last_sync: d.last_sync,
        })
        .collect();
    list.sort_by(|a, b| b.is_this_device.cmp(&a.is_this_device).then(b.last_sync.cmp(&a.last_sync)));
    Ok(list)
}

/// Removes another device from the group: the key is rotated so it can't
/// read anything synced from now on. Revoke its app password in
/// Nextcloud first, so it can't reach the server either; with `erase` only
/// after it erased its data (it must reach the server to learn about it).
pub fn sync_remove_device(device_id: String, erase: bool) -> CoreResult<SyncResult> {
    let id = crate::domain::parse_id(&device_id)?;
    with_engine(|e| {
        e.request_removal(id, erase)?;
        e.sync()
    })
    .map(Into::into)
}

/// Devices removed with a request to erase their data: waiting ones, and the
/// ones that erased it in the last 30 days.
pub fn sync_erase_requests() -> CoreResult<Vec<SyncEraseRequest>> {
    let since = crate::clock::wall_ms() - ERASED_SHOWN_MS;
    Ok(with_db(engine::erase_requests)?
        .into_iter()
        .filter(|r| r.erased_at.is_none_or(|t| t >= since))
        .map(|r| SyncEraseRequest { id: r.device.to_string(), name: r.name, erased_at: r.erased_at })
        .collect())
}

/// Stops syncing on this device and signs out; the data stays. The app
/// password (Nextcloud), device token (RustyLocker) or the app's Google access
/// is revoked when the server can be reached.
pub fn sync_disconnect() -> CoreResult<()> {
    let _guard = SYNC_LOCK.lock().unwrap_or_else(|e| e.into_inner());
    match with_db(stored_login)? {
        Some(Login::Nextcloud { server_url, login, app_password, .. }) => {
            let _ = webdav::revoke_app_password(&server_url, &login, &app_password);
        }
        Some(Login::Locker { server_url, token, .. }) => {
            if let Ok(l) = Locker::new(&server_url, &token) {
                let _ = l.sign_out();
            }
        }
        Some(Login::Google { .. }) if TEST_LOGIN.load(Ordering::Relaxed) => {}
        Some(Login::Google { refresh_token, .. }) => {
            let token = refresh_token.or_else(|| GOOGLE_TOKEN.lock().unwrap().clone());
            if let Some(t) = token {
                let _ = gdrive::revoke(&t);
            }
        }
        None => {}
    }
    *GOOGLE_TOKEN.lock().unwrap() = None;
    with_tx(|tx| engine::disconnect(tx))
}
