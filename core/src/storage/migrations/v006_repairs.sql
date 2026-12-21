-- One-off work: repairs and fitted equipment that needn't be tracked.
-- `record` is rebuilt to allow the kind; every kind but an expense still
-- needs an odometer reading. Runs with foreign keys off (see migrations.rs).

CREATE TABLE record_new (
    id            BLOB PRIMARY KEY CHECK (length(id) = 16),
    vehicle_id    BLOB NOT NULL REFERENCES vehicle(id),
    kind          TEXT NOT NULL CHECK (kind IN ('mileage', 'maintenance', 'tracking', 'fuel', 'expense', 'repair')),
    date          TEXT NOT NULL,
    odometer      INTEGER CHECK (odometer >= 0),
    cost          INTEGER CHECK (cost >= 0), -- minor units of the vehicle's currency
    notes         TEXT NOT NULL DEFAULT '',
    created_at    INTEGER NOT NULL,
    updated_at    INTEGER NOT NULL,
    deleted       INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
    CHECK (kind <> 'mileage' OR cost IS NULL),
    CHECK (kind = 'expense' OR odometer IS NOT NULL)
) STRICT;
INSERT INTO record_new SELECT id, vehicle_id, kind, date, odometer, cost, notes, created_at, updated_at, deleted
FROM record;
DROP TABLE record;
ALTER TABLE record_new RENAME TO record;
CREATE INDEX record_vehicle_date ON record(vehicle_id, date, odometer);
CREATE INDEX record_updated ON record(updated_at);

-- What was done. Travels with its record, like the other children.
CREATE TABLE record_repair (
    record_id BLOB PRIMARY KEY REFERENCES record(id),
    title     TEXT NOT NULL CHECK (title <> ''),
    work      TEXT NOT NULL CHECK (work IN ('repair', 'upgrade'))
) STRICT, WITHOUT ROWID;
