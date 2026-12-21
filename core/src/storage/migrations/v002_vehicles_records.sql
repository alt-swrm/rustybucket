-- Phase 2: vehicles, maintenance types, records.

CREATE TABLE vehicle (
    id                BLOB PRIMARY KEY CHECK (length(id) = 16),
    name              TEXT NOT NULL,
    make              TEXT,
    model             TEXT,
    year              INTEGER,
    plate             TEXT,
    vin               TEXT,
    distance_unit     TEXT NOT NULL CHECK (distance_unit IN ('km', 'mi')),
    currency_code     TEXT NOT NULL CHECK (length(currency_code) = 3),
    archived          INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1)),
    sort_order        INTEGER NOT NULL DEFAULT 0,
    created_at        INTEGER NOT NULL,
    updated_at        INTEGER NOT NULL,
    deleted           INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1))
) STRICT;

-- What can be serviced, per vehicle, with its interval. Either interval may
-- be absent, not both. The baseline says when it was last done before the
-- first record in the app (bought used, switched apps).
CREATE TABLE maintenance_type (
    id                BLOB PRIMARY KEY CHECK (length(id) = 16),
    vehicle_id        BLOB NOT NULL REFERENCES vehicle(id),
    name              TEXT NOT NULL,
    system_key        TEXT, -- seeded preset, e.g. 'spark_plugs'
    interval_distance INTEGER CHECK (interval_distance > 0),
    interval_months   INTEGER CHECK (interval_months > 0),
    baseline_date     TEXT,
    baseline_odometer INTEGER CHECK (baseline_odometer >= 0),
    archived          INTEGER NOT NULL DEFAULT 0 CHECK (archived IN (0, 1)),
    sort_order        INTEGER NOT NULL DEFAULT 0,
    created_at        INTEGER NOT NULL,
    updated_at        INTEGER NOT NULL,
    deleted           INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
    CHECK (interval_distance IS NOT NULL OR interval_months IS NOT NULL)
) STRICT;
CREATE INDEX maintenance_type_vehicle ON maintenance_type(vehicle_id);

-- Every record carries the odometer, so all of them feed mileage progress.
-- Kinds grow later: 'tracking' (phase 3), 'fuel' and 'expense' (phase 5).
CREATE TABLE record (
    id            BLOB PRIMARY KEY CHECK (length(id) = 16),
    vehicle_id    BLOB NOT NULL REFERENCES vehicle(id),
    kind          TEXT NOT NULL CHECK (kind IN ('mileage', 'maintenance')),
    date          TEXT NOT NULL,
    odometer      INTEGER NOT NULL CHECK (odometer >= 0),
    cost          INTEGER CHECK (cost >= 0), -- minor units of the vehicle's currency
    notes         TEXT NOT NULL DEFAULT '',
    created_at    INTEGER NOT NULL,
    updated_at    INTEGER NOT NULL,
    deleted       INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
    CHECK (kind = 'maintenance' OR cost IS NULL)
) STRICT;
CREATE INDEX record_vehicle_date ON record(vehicle_id, date, odometer);

-- The types a maintenance record covers (one visit, several jobs). No version
-- of its own: the set travels with its record, so changing it bumps the
-- record's updated_at.
CREATE TABLE record_maintenance (
    record_id BLOB NOT NULL REFERENCES record(id),
    type_id   BLOB NOT NULL REFERENCES maintenance_type(id),
    PRIMARY KEY (record_id, type_id)
) STRICT, WITHOUT ROWID;
CREATE INDEX record_maintenance_type ON record_maintenance(type_id);
