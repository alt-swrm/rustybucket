-- Sync (docs/DESIGN.md, phase 4). Everything here is local to the device:
-- never in backups or snapshots, and left alone by restores.

-- "Changed since the push watermark" scans.
CREATE INDEX record_updated ON record(updated_at);
CREATE INDEX vehicle_updated ON vehicle(updated_at);
CREATE INDEX maintenance_type_updated ON maintenance_type(updated_at);
CREATE INDEX tracked_item_updated ON tracked_item(updated_at);

-- This device's sync identity and connection.
CREATE TABLE sync_state (
    id             INTEGER PRIMARY KEY CHECK (id = 1),
    device_id      BLOB NOT NULL CHECK (length(device_id) = 16),
    device_name    TEXT NOT NULL,
    box_secret     BLOB NOT NULL CHECK (length(box_secret) = 32),  -- X25519
    sign_secret    BLOB NOT NULL CHECK (length(sign_secret) = 32), -- Ed25519 seed
    backend        TEXT,              -- 'webdav' | 'gdrive'; NULL = not connected
    server_url     TEXT,
    username       TEXT,              -- Nextcloud login, or the Google account's email
    user_id        TEXT,              -- Nextcloud user id (the WebDAV path)
    app_password   TEXT,              -- Nextcloud app password, or Google refresh token
    folder         TEXT,
    sync_id        BLOB CHECK (sync_id IS NULL OR length(sync_id) = 16),
    key_epoch      INTEGER,
    sync_key       BLOB CHECK (sync_key IS NULL OR length(sync_key) = 32),
    push_watermark INTEGER NOT NULL DEFAULT 0, -- local rows with updated_at > this are unpushed
    own_seq        INTEGER NOT NULL DEFAULT 0, -- last batch seq this device uploaded
    last_sync_at   INTEGER,
    last_error     TEXT
) STRICT;

-- Last batch seq applied, per remote device.
CREATE TABLE sync_cursor (
    device_id BLOB PRIMARY KEY CHECK (length(device_id) = 16),
    seq       INTEGER NOT NULL
) STRICT, WITHOUT ROWID;

-- Every key epoch's sync key this device knows, so files written before a
-- rotation stay readable.
CREATE TABLE sync_epoch (
    epoch INTEGER PRIMARY KEY,
    key   BLOB NOT NULL CHECK (length(key) = 32)
) STRICT;

-- Group members' public keys, pinned the first time they are seen. Key
-- rotations are only accepted when signed by a pinned member.
CREATE TABLE sync_member (
    device_id      BLOB PRIMARY KEY CHECK (length(device_id) = 16),
    name           TEXT NOT NULL,
    box_public     BLOB NOT NULL CHECK (length(box_public) = 32),
    sign_public    BLOB NOT NULL CHECK (length(sign_public) = 32),
    removed        INTEGER NOT NULL DEFAULT 0 CHECK (removed IN (0, 1)),
    removed_after  INTEGER,            -- a removed device's batches after this seq are ignored
    remove_pending INTEGER NOT NULL DEFAULT 0 CHECK (remove_pending IN (0, 1)),
    erase          INTEGER NOT NULL DEFAULT 0 CHECK (erase IN (0, 1)),
    erased_at      INTEGER             -- when it reported the erase (unix ms)
) STRICT, WITHOUT ROWID;
