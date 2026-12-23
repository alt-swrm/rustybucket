# RustyBucket — car maintenance tracker: design plan

## Architecture (reuse RustyCoin's choices)
- Rust core crate (`core/`) holds all logic; Flutter UI (`app/`) via flutter_rust_bridge v2; targets Android, Linux, Windows.
- SQLCipher vault (rusqlite bundled-sqlcipher), Argon2id-wrapped key, PIN/password + recovery code, biometrics; error codes not strings; UUIDv7 ids.
- Sync: port RustyCoin's model as-is (HLC `updated_at`, soft deletes, newer-row-wins, encrypted batches on Nextcloud WebDAV / Google Drive, QR pairing); encrypted backup/restore.
- Copy/extract shared modules (crypto, vault, sync, backup) from rustycoin rather than rewrite; later maybe a shared crate.

## Data model
- `vehicle`: name, plate, VIN, distance unit (km/mi), initial odometer — multi-car from day one.
- `odometer_reading`: vehicle, date, mileage, source (manual / derived from another record). Every record type writes one, so all records feed mileage progress.
- `maintenance_type`: name, interval_km?, interval_months?, "whichever first"; seeded presets (oil, spark plugs, filters, brake fluid, timing belt…), user-editable per vehicle.
- `maintenance_record`: vehicle, type(s), date, mileage, cost?, notes. One visit can cover several types.
- `tracked_item`: e.g. "Summer tyres", "Winter tyres", "Roof rack"; optional group so tyre sets are mutually exclusive (installing winter removes summer).
- `tracking_event`: item, install|remove, date, mileage. Distance/time per item = sum of install→remove spans (open span uses latest mileage).
- `fuel_record`: litres/kWh, price per unit and total, full-tank flag, station — consumption via full-to-full method, spending per period.
- `expense`: vehicle, date, mileage?, category (insurance, tax, parts, wash…), amount, currency, notes.
- Validation: mileage must be monotonic by date per vehicle (warn, allow override for odometer replacement).

## Calculations (Rust, unit-tested)
- Daily-mileage rate: linear regression / weighted average over last N months of readings (fallback: all history).
- Next due per maintenance type: due_km = last_km + interval_km; due_date = last_date + interval_months; projected date for due_km from rate; report the sooner, with "overdue" / "due soon" thresholds.
- Never-done types: base on vehicle purchase date/mileage or ask user for last known service.
- Tracking totals: km and days per item, per season, lifetime; current tyre set shown on home.

## Reminders
- Mileage nag: if no record for a configurable period (default 30 days), notify "Add current mileage".
- Due-soon notifications for maintenance (by projected date or km threshold). Android: WorkManager; desktop: check on launch.

## UI tabs
- Home/Timeline: all records newest first, quick "+ mileage" button, FAB for maintenance / install-remove / fuel.
- Reports: upcoming maintenance list (sorted by soonest projected date), tracking totals per item, mileage chart, cost per year.
- Settings: vehicles, maintenance types & intervals, tracked items, reminder period, units, security, sync, backup.

## Phases
1. Scaffold from rustycoin (vault, crypto, FRB, Flutter shell, Linux build).
2. Vehicles, odometer, maintenance types/records, next-due calc + Reports.
3. Tracked items + totals; mileage reminders/notifications.
4. Sync + backup; Windows build.
5. Fuel records (consumption + spending), expense records, cost reports; general CSV export.

## Decisions
- Multiple vehicles: required; every screen has a vehicle switcher, Reports can compare vehicles.
- Costs: stored on maintenance and fuel records (amount + currency, i64 minor units like RustyCoin), plus a generic `expense` record (insurance, tax, parking, wash, parts).
- Fuel: both consumption (L/100 km, full-to-full) and spending (per month/year, cost per km).

## RustyCoin integration (recommendation)
- Keep RustyBucket standalone with its own costs: separate vaults/keys make live integration costly, and the app must work without RustyCoin.
- Share code, not data: pull crypto/vault/sync/backup into a common crate both apps use.
- No data integration: RustyCoin picks up car expenses on its own (bank notifications/imports).

## CSV export (general)
- Export per vehicle or all: records (maintenance, mileage, tracking events, fuel, expenses) in one CSV with a type column, or one file per record type.
- Filters: date range, record types; units and currency as stored, ISO dates, UTF-8 with header row.

## Phase 1 status (scaffold) — done 2026-12-21
- `core/`: Rust crate `rustybucket_core` — crypto, vault (keys.json + SQLCipher `rustybucket.db`), storage/migrations (v001: `setting`), settings (auto-lock), FRB API (vault, settings, system).
- Copied from RustyCoin @ dac7e90 (crypto, vault, keyfile, storage, lock UI, BiometricChannel); erase/notification/sync parts left out. Shared crate planned with sync in phase 4.
- `app/`: Flutter (Android, Linux, Windows), Riverpod, l10n en + uk; lock flow, Records/Reports placeholders, Settings (fingerprint, auto-lock, change PIN, new recovery code, about).
- Regenerate bindings: `cd app && flutter_rust_bridge_codegen generate`.

## Phase 2 status (vehicles, records, forecast) — done 2026-12-21
- Schema v002: `vehicle`, `maintenance_type` (per vehicle, interval distance and/or months, optional baseline "last done before the app"), `record` (kind mileage|maintenance, date, odometer, cost), `record_maintenance` (types a visit covers; travels with its record for sync).
- Distances are stored in the vehicle's unit, fixed at creation. Costs are minor units (2 decimals assumed in the UI).
- Presets (10 types, km/months) are seeded per vehicle with localized names; miles are rounded to 500. Spark plugs default to 60 000 km / 60 months (iridium/platinum, the common modern value).
- Odometer check: a reading that's below an earlier day's or above a later day's needs confirmation; same-day readings are free.
- Forecast: least-squares rate over the last 365 days (fallback: all history; needs ≥14 days span). Due = sooner of last+months and the date the rate reaches last+distance. Status: overdue / due soon (≤30 days or ≤1000 units) / ok / unknown (never done, no baseline).
- UI: vehicle switcher, Records tab (add mileage / maintenance, edit, delete), Reports tab (summary + due list), Settings → Vehicles → Maintenance types.
- Tests: `tool/test_all.sh`.

## Phase 3 status (tracking, reminders) — done 2026-12-21
- Schema v003: `record` rebuilt to allow kinds tracking, fuel, expense (migrations run with foreign keys off and check references before commit); `tracked_item` (name, slot, initial distance); `tracking_event` (record → item, install|remove).
- Items sharing a slot (e.g. Tyres) exclude each other: installing winter tyres closes the summer span at that reading. Duplicate installs and removals of an item that isn't on are ignored. An open span runs to today's estimated odometer.
- Totals per item: distance (incl. distance before the app), days, and every span; shown on Reports under Tracking.
- Mileage reminder: setting `mileage_reminder_days` (default 30, 0 = off); due when the latest record (or vehicle creation) is older. In-app banner on Records.
- Notifications (Android only, device setting, default on): rescheduled whenever reminder data changes while unlocked; one for mileage (earliest due, at 10:00, at least tomorrow), one for maintenance (7 days before the earliest non-overdue due date). Generic text: nothing about the vehicle on the lock screen. Desktop: banners only.
- Android compileSdk 37 (flutter_local_notifications 23), core library desugaring.

## Phase 4 status (sync, backup) — done 2026-12-21
- **Shared code:** RustyCoin and RustyBucket now share `rustykit` (github.com/alt-swrm/rustykit, checked out next to this repo; core/Cargo.toml uses `path = "../../rustykit"`). It holds crypto, the vault and key file, the HLC, and the sync building blocks: envelope, key rotation, pairing, the remote store trait, WebDAV and Google Drive.
  - Each app passes a `Profile`. RustyBucket's is name "RustyBucket", label "rustybucket", magic "RB". These go into key derivation and file headers, so they must never change.
  - The keyslot additional data stays "rustybucket/keyslot/v1/". A fixture test opens a vault created before the switch.
- **Sync engine:** ported from RustyCoin into core/src/sync/, with the same protocol, folder layout and cycle.
  - Synced tables, parents first: vehicle, maintenance_type, tracked_item, record.
  - record_maintenance and tracking_event travel with their record, in a batch's `children`.
  - Settings stay on each device (auto-lock, reminder interval).
  - Merge rule: the newer `updated_at` wins. A live row that references a deleted vehicle, type or item brings it back.
  - No same-name collision handling: names are only unique in the editors, so two devices that each add "Car" keep two vehicles.
  - Tombstones are purged after 90 days. Without sync this happens at unlock; with sync, inside the sync cycle.
- **Timestamps:** `clock::now_ms()` is now the HLC, seeded from the stored rows on open.
- **Backup:** `.rbbak` files, magic "RBBAK", crypto label "rustybucket/backup/v1/", restore by replace or merge.
- **UI:** copied from RustyCoin.
  - Settings → Sync: Nextcloud via browser or app password, Google Drive, start, join, pair (QR code), remove a device with optional erase, disconnect.
  - Settings → Backup.
  - The first-vehicle screen offers "Join existing sync".
  - The erased-device notice is shown on the lock screen.
- **Android:** GoogleAuthChannel.kt (channel "rustybucket/google"), the device-name channel, the INTERNET permission and play-services-auth.
- **Google Drive** needs RustyBucket's own OAuth clients:
  - Desktop: build with `RB_GOOGLE_CLIENT_ID` / `RB_GOOGLE_CLIENT_SECRET`.
  - Android: an OAuth client for dev.rustybucket.app with the release certificate's SHA-1 in Google Cloud.
  - Until then, the Google Drive option is hidden on desktop and fails on Android.
- **Tests:**
  - Rust: 49, including the sync protocol suite.
  - Integration: sync_test (two devices through a real Nextcloud; skipped without RC_NEXTCLOUD_URL) and backup_test.

## Phase 5 status (fuel, expenses, costs, CSV) — done 2026-12-21
- **Schema v005:**
  - `record` rebuilt so an expense may go without an odometer reading. Every other kind still needs one, and only records with a reading feed the forecast.
  - New child tables `record_fuel` (quantity in thousandths, full, missed) and `record_expense` (category). They travel with their record in sync and backups and are purged with it.
  - `vehicle.fuel_unit`: l, US gal or kWh. It can change until the vehicle has fill-ups.
- **Expense categories:** insurance, tax, parking, wash, parts, tolls, fines, other. An unknown category from a newer version reads as "other".
- **Consumption:** measured from one full tank to the next; partial fills in between are added. A fill marked "missed earlier fill-ups" drops the span it ends.
  - Shown as l/100 km (or kWh/100 km) for kilometres, and mpg (or mi/kWh) for miles.
  - Reports shows the average over all measured spans, the last span, and the total fuel with its average price.
- **Costs** (Reports): last 12 months, all time, cost per 100 distance units (also for fuel alone), and each year broken down by maintenance, fuel, tracking and expense categories.
  - Distance is from the lowest to the highest reading.
  - Amounts are in the vehicle's currency; vehicles aren't added together because their currencies can differ.
- **CSV export** (Settings → Export to CSV):
  - Pick all or one vehicle, an optional date range, and which kinds to include. The file is UTF-8 with a byte order mark, CRLF line ends, one row per record and 16 columns.
  - Text cells starting with `=`, `+`, `-` or `@` get a leading `'`, so a spreadsheet won't run them as formulas.
- **Tests:**
  - Rust: 59 (fuel spans, cost totals, CSV formatting, validation, and fuel and expense rows through sync merge).
  - Integration: fuel_costs_test (UI entry, Reports, export). All the other integration tests pass, including sync against a real Nextcloud.

## Repairs and upgrades — added 2026-12-21
- New record kind `repair` for one-off work that isn't periodic maintenance and isn't tracked: a fix (replaced alternator) or added equipment (dashcam, tow bar).
- Schema v006: `record` is rebuilt so its kind check allows `repair`. The `record_repair` child table holds `title` (required) and `work` (repair | upgrade); it travels, backs up and is purged with its record.
- A repair needs an odometer reading; the cost is optional.
- Reports → Costs shows Repairs and Upgrades as separate lines.
- CSV export: `category` holds the kind of work for repairs, and a new `title` column comes before `notes` (17 columns).
- Devices with schema v005 get "update required" from v006 peers.

## Optional odometer and estimates — added 2026-12-22
- Schema v007: only mileage and fuel records must have a reading. Maintenance, tracking, repair and expense records may leave it empty when it isn't known (old services, work done elsewhere).
- `forecast::odometer_at(readings, rate, date)` estimates the reading on any date:
  - On a reading's date: that reading.
  - Between two readings: interpolated by days, never running backwards.
  - After the last reading: extended at the driving rate.
  - Before the first: extended backwards at the driving rate, not below 0; unknown without a rate.
- Estimates are computed when needed and never stored, so they follow the readings as these change. They never feed the driving rate, the mileage reminder or the cost distance.
- Where they appear:
  - `Record.estimated_odometer` (maintenance, tracking, repair); the list shows "≈ 48,965 km".
  - "Last done" in the forecast (`DueItem.last_odometer_estimated`, shown with "≈"), and from it the due-at mileage.
  - Tracking span ends.
  - The record editor hints the estimate for the chosen date. Before this it hinted today's estimate whatever the date, so a 2023 record showed ~81 000 km.
- The CSV keeps the odometer as entered: empty when it wasn't.
- Devices with schema v006 get "update required" from v007 peers.

## RustyLocker sync — added 2026-12-22
- Third storage next to Nextcloud and Google Drive: the self-hosted RustyLocker (github.com/alt-swrm/rustylocker), through rustykit's `sync::locker`. Backend id `locker` in `sync_state` and in pairing codes; the code format is unchanged.
- Sign-in: server address, username and password once (`sync_locker_connect`). The server hands out a per-device token, kept in `sync_state.app_password`, and lists the device as "RustyBucket on <device>". Disconnect signs the token out.
- Files go under the account's `RustyBucket/` folder, like on Nextcloud. The server knows no app names.
- Change feed: while the app is unlocked and in the foreground, `SyncController` long-polls `sync_wait_for_changes` (50 s each) and syncs when another device changed `RustyBucket/`. A sync that pulled something shows "Synced changes from another device". Going to the background stops the loop; coming back syncs once and restarts it. Nothing runs while the app is closed.
- A sync that brings nothing new uploads nothing, or two open apps would keep waking each other. The device file with its "last sync" is therefore refreshed at most every 10 minutes (`Limits::device_file_interval_ms`).
- Errors: `unauthorized` and `protocol` read as RustyLocker's, not Nextcloud's. Removing a device asks to revoke it in RustyLocker's Devices page.
- Tests: `two_devices_sync_through_rustylocker` (core) and `integration_test/locker_sync_test.dart` run against rustylocker's `tool/test_server.sh start` (`RL_TEST_URL`); skipped without it.

## Builds (GitHub Actions)
- `.github/workflows/build.yml` runs only when started by hand (Actions tab, or `gh workflow run build.yml -R alt-swrm/rustybucket`). It checks out rustykit next to the repository.
  - Linux: built on Ubuntu 22.04, so it runs on glibc 2.35 and newer. Produces a .tar.gz and an AppImage (tool/package_linux.sh).
  - Android: one release APK per ABI.
- Build number: tool/build_number.sh, the count of 10-minute steps since 2026-10-12. It is Android's versionCode and appears in the artifact names.
- **Signing:** the release key is `~/.android/rustybucket-release.jks` (alias `rustybucket`, password in `~/.android/rustybucket-release.properties`), valid until 2054.
  - SHA-1 60:A9:A7:20:93:D6:53:78:F1:07:D5:0B:5E:5F:4B:56:79:E7:99:B6, which the Android OAuth client for Google Drive needs.
  - Local release builds read app/android/key.properties (git-ignored). CI uses the secrets ANDROID_KEYSTORE (base64 of the .jks) and ANDROID_KEYSTORE_PASSWORD.
  - Lose the key and installed apps can't be updated: keep a backup.
- Optional secrets RB_GOOGLE_CLIENT_ID / RB_GOOGLE_CLIENT_SECRET put Google Drive into the desktop build.
- Android launcher icon: an adaptive icon (a car whose grille is a wrench, also used for themed icons), generated by tool/make_icon.py. The Linux icon (app/linux/packaging) is still a placeholder.
