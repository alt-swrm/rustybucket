-- Phase 3: tracked items (tyre sets, roof rack) and their install/remove
-- records. `record` is rebuilt to widen its kind CHECK, also for the kinds
-- phase 5 adds (fuel, expense), so it needn't be rebuilt again. Runs with
-- foreign keys off (see migrations.rs); references are checked afterwards.

CREATE TABLE record_new (
    id            BLOB PRIMARY KEY CHECK (length(id) = 16),
    vehicle_id    BLOB NOT NULL REFERENCES vehicle(id),
    kind          TEXT NOT NULL CHECK (kind IN ('mileage', 'maintenance', 'tracking', 'fuel', 'expense')),
    date          TEXT NOT NULL,
    odometer      INTEGER NOT NULL CHECK (odometer >= 0),
    cost          INTEGER CHECK (cost >= 0), -- minor units of the vehicle's currency
    notes         TEXT NOT NULL DEFAULT '',
    created_at    INTEGER NOT NULL,
    updated_at    INTEGER NOT NULL,
    deleted       INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
    CHECK (kind <> 'mileage' OR cost IS NULL)
) STRICT;
INSERT INTO record_new SELECT id, vehicle_id, kind, date, odometer, cost, notes, created_at, updated_at, deleted
FROM record;
DROP TABLE record;
ALTER TABLE record_new RENAME TO record;
CREATE INDEX record_vehicle_date ON record(vehicle_id, date, odometer);

-- Something fitted to a vehicle for a while. Items sharing a `slot` (e.g.
-- 'tyres') exclude each other: installing one takes the other off.
CREATE TABLE tracked_item (
    id               BLOB PRIMARY KEY CHECK (length(id) = 16),
    vehicle_id       BLOB NOT NULL REFERENCES vehicle(id),
    name             TEXT NOT NULL,
    slot             TEXT,
    -- Distance it had already done before the app.
    initial_distance INTEGER NOT NULL DEFAULT 0 CHECK (initial_distance >= 0),
    archived         INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1)),
    sort_order       INTEGER NOT NULL DEFAULT 0,
    created_at       INTEGER NOT NULL,
    updated_at       INTEGER NOT NULL,
    deleted          INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1))
) STRICT;
CREATE INDEX tracked_item_vehicle ON tracked_item(vehicle_id);

-- What a tracking record does. Travels with its record (no version of its own).
CREATE TABLE tracking_event (
    record_id BLOB PRIMARY KEY REFERENCES record(id),
    item_id   BLOB NOT NULL REFERENCES tracked_item(id),
    action    TEXT NOT NULL CHECK (action IN ('install', 'remove'))
) STRICT;
CREATE INDEX tracking_event_item ON tracking_event(item_id);
