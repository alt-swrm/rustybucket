-- Phase 5: fuel and expense records. Runs with foreign keys off (see
-- migrations.rs); references are checked afterwards.

-- What fuel quantities are measured in. Like the distance unit, fixed once
-- the vehicle has fuel records.
ALTER TABLE vehicle ADD COLUMN fuel_unit TEXT NOT NULL DEFAULT 'l' CHECK (fuel_unit IN ('l', 'gal', 'kwh'));

-- `record` is rebuilt so an expense (insurance, tax) can go without an
-- odometer reading; every other kind still needs one.
CREATE TABLE record_new (
    id            BLOB PRIMARY KEY CHECK (length(id) = 16),
    vehicle_id    BLOB NOT NULL REFERENCES vehicle(id),
    kind          TEXT NOT NULL CHECK (kind IN ('mileage', 'maintenance', 'tracking', 'fuel', 'expense')),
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

-- A fill-up (or charge). Travels with its record, like the other children.
CREATE TABLE record_fuel (
    record_id BLOB PRIMARY KEY REFERENCES record(id),
    quantity  INTEGER NOT NULL CHECK (quantity > 0),         -- thousandths of the vehicle's fuel unit
    full      INTEGER NOT NULL CHECK (full IN (0, 1)),       -- filled to the brim: closes a consumption span
    missed    INTEGER NOT NULL DEFAULT 0 CHECK (missed IN (0, 1)) -- fill-ups before this one weren't recorded
) STRICT, WITHOUT ROWID;

-- What an expense was for: insurance, tax, parking, wash, parts, tolls, fines, other.
CREATE TABLE record_expense (
    record_id BLOB PRIMARY KEY REFERENCES record(id),
    category  TEXT NOT NULL
) STRICT, WITHOUT ROWID;
