-- Schema v1. Conventions for every table that follows:
--   ids are UUIDv7 as 16-byte BLOBs; money is INTEGER minor units + currency code;
--   distances are INTEGER whole units of the vehicle's unit (km or mi);
--   timestamps are INTEGER unix ms (UTC), calendar dates are TEXT 'YYYY-MM-DD';
--   synced rows carry created_at, updated_at (HLC once sync lands) and a
--   soft-delete flag (deleted = 1) so deletions can sync.

CREATE TABLE setting (
    key        TEXT PRIMARY KEY,
    value      TEXT NOT NULL,
    updated_at INTEGER NOT NULL DEFAULT 0
) STRICT;
