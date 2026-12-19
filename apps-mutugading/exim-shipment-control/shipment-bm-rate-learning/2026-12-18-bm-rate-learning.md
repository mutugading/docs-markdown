# Import BL: BM rates learned from typed rates — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A BM % typed on an import BL is written into the HS Tariff / HS Preference master on save,
flagged "Never reviewed", so the next BL resolves it instead of it being retyped.

**Architecture:** One boolean flag per HS master table (Ports pattern: `shp_auto_registered`). A new
`ShipBmRateLearner` service, called inside `ShipImportFileService::save()`'s transaction, writes typed
rates through two new `ShipHsRepositoryInterface` methods that own the overwrite rules. The two master
pages get the Never-reviewed badge / filter / export column; the BL screen gets a rate-edit fix and a hint.

**Tech Stack:** Laravel 12, Livewire 3, Pest 4 (SQLite), Oracle migrations (`oracle_mgthris`).

**Spec:** `.docs-me/superpowers/shipment-bm-rate-learning/2026-12-18-bm-rate-learning-design.md`

## Global Constraints

- Flag columns: `ship_hs_tariff.shh_auto_registered`, `ship_hs_preference.shr2_auto_registered`, boolean, default false.
- Badge text exactly `Never reviewed` (variant `warning`); filter is the existing `_unreviewed-filter` partial bound to `int $unreviewedOnly`; export column `'Reviewed'` → `'Never reviewed'` / `'Maintained'`.
- Saving a row by hand on its master page clears the flag.
- A BL never changes a row whose flag is false, nor an inactive row.
- Learned row: `valid_from` = BL rate date (`pib_date` ?: `bl_date` ?: today), `valid_to` null, active, PPN/PPnBM/PPh null.
- "Typed" = `bm_source` is `MANUAL` or blank — the same rule `ShipBmResolver::applyTo()` uses.
- Tests: `php artisan test --parallel --processes=4 <path>`; style: `vendor/bin/pint --parallel --dirty`.
- Commits: Conventional Commits, scope `finance`; read `.github/COMMIT_CONVENTION.md` first. Never push.
- Activity log in tests: query `Modules\Core\Models\MgtHris\Master\Logs\ActivityLog`, never Spatie's model.

## Review Focus

1. A later-dated row already exists for the key (someone keyed next year's rate) → the learned row must close the day before it, not overlap it.
2. A scheme is picked but origin country is blank → learn nothing (the typed rate is a preference rate, filing it as MFN is wrong).
3. Two items on one BL type different rates for the same HS → last one wins, one row, no overlap error.
4. The same BL saved twice → second save changes nothing (no duplicate row).
5. HS code that cannot be normalised (`"54.02"`) or a null `bm_pct` → skipped, save still succeeds.

Each has a test in Task 2.

---

### Task 1: Never-reviewed flag on the two HS master pages

**Files:**
- Create: `Modules/Finance/database/migrations/2026_12_18_110000_add_auto_registered_to_ship_hs_rates.php`
- Modify: `Modules/Finance/app/Models/MgtHris/Master/Shipment/ShipHsTariff.php`, `ShipHsPreference.php` (fillable + `boolean` cast)
- Modify: `Modules/Finance/database/factories/Shipment/ShipHsTariffFactory.php`, `ShipHsPreferenceFactory.php` (add `autoRegistered(): static`)
- Modify: `Modules/Finance/app/Services/Master/Shipment/ShipHsTariffService.php`, `ShipHsPreferenceService.php`
- Modify: `Modules/Finance/app/Livewire/Master/Shipment/ShipHsTariffManager.php`, `ShipHsPreferenceManager.php`
- Modify: `Modules/Finance/resources/views/livewire/master/shipment/ship-hs-tariff-manager.blade.php`, `ship-hs-preference-manager.blade.php`, `partials/_preference-filters.blade.php`
- Test: `tests/Feature/Finance/Shipment/ShipFrontOfficeMasterPagesTest.php`

**Interfaces:**
- Produces: columns `shh_auto_registered`, `shr2_auto_registered`; factory state `autoRegistered()` on both factories; service filter key `'unreviewed' => bool`.

- [ ] **Step 1: Write the failing tests** (copy the facility pair at `ShipMasterPagesTest.php:85-111`):
  - `it('clears the never-reviewed flag when an HS tariff is saved by hand')` — `ShipHsTariff::factory()->code('99887766', 7.5)->autoRegistered()->create()`; page `assertSee('Never reviewed')`; `edit` → set `form.bm_pct_mfn` 8 → `save` → `assertHasNoErrors`; expect row `shh_auto_registered` false.
  - `it('filters HS tariffs down to the ones nobody has reviewed')` — one learned `99887766`, one maintained `polyesterYarn()`; `set('unreviewedOnly', 1)` → `assertSee('99887766')`, `assertDontSee('54023300')`.
  - Same two for preferences (`ShipHsPreferenceManager`, `shr2_auto_registered`).
  - `it('exports the review state of an HS tariff')` — `exportRows()` on `ShipHsTariffService` contains `'Reviewed' => 'Never reviewed'` for the learned row.
- [ ] **Step 2:** Run `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipFrontOfficeMasterPagesTest.php` — expect the new tests FAIL (unknown column / state).
- [ ] **Step 3: Migration** — one file, both columns, Ports' shape (`2026_11_20_090000_add_auto_registered_to_ship_port.php`): `migrationKey = 'ship_hs_auto_registered'`, `hasTable`/`hasColumn` guard per table, empty `down()`.
- [ ] **Step 4: Models + factories** — fillable + cast; `autoRegistered()` sets the flag true.
- [ ] **Step 5: Services** — in `save()`, set the flag `false` in `$attributes` on both create and update (editing by hand is the review). Add `applyFilters()` to `ShipHsTariffService` and extend the one on `ShipHsPreferenceService`: `if (($filters['unreviewed'] ?? false) === true) $query->where('<prefix>_auto_registered', true);`. Add export column `'Reviewed'`.
- [ ] **Step 6: Managers** — `#[Url(as: 'unreviewed', except: 0)] public int $unreviewedOnly = 0;`; add to `extraFilterProperties()`; `exportFilters()` returns `'unreviewed' => $this->unreviewedOnly === 1` (tariff manager gains `extraFilterProperties`/`exportFilters` and passes `exportFilters()` to `paginate()` like `ShipFacilityManager`).
- [ ] **Step 7: Views** — tariff page `_filter` include gets `'extraView' => '…partials._unreviewed-filter'`; `_preference-filters` `@include`s `_unreviewed-filter`. Badge beside the HS code cell, as `ship-port-manager.blade.php:72-75`, tooltip `Learned from a rate typed on an import BL - edit to mark it reviewed`. Add `unreviewedOnly` to the `wire:target` of the loading overlay.
- [ ] **Step 8:** Re-run the Step 2 command — PASS.
- [ ] **Step 9:** `vendor/bin/pint --parallel --dirty`, then commit `feat(finance): add a never-reviewed flag to the HS tariff and preference masters`.

---

### Task 2: Learn typed rates when a BL is saved

**Files:**
- Modify: `Modules/Finance/app/Interfaces/Transaction/Shipment/ShipHsRepositoryInterface.php` (doc: no longer read-only — it also learns)
- Modify: `Modules/Finance/app/Repositories/Transaction/Shipment/EloquentShipHsRepository.php`
- Create: `Modules/Finance/app/Services/Transaction/Shipment/ShipBmRateLearner.php`
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipImportFileService.php` (constructor + `save()` at :509-519)
- Test: `tests/Feature/Finance/Shipment/ShipBmRateLearningTest.php` (new; reuse `blForm()`/`blItemRow()`-style rows through `ShipImportFileInput` for the end-to-end cases, `app(ShipBmRateLearner::class)` + `ShipImportItemData::fromForm()` for the rule cases)

**Interfaces:**
- Consumes: Task 1 columns.
- Produces:
  - `ShipHsRepositoryInterface::learnTariff(string $hsCode, float $bmPct, mixed $asOf): ?ShipHsTariff` — the row created/updated, null when left alone.
  - `ShipHsRepositoryInterface::learnPreference(string $hsCode, string $originCountry, ShipPreferenceSchemeEnum $scheme, float $bmPct, mixed $asOf): ?ShipHsPreference`
  - `ShipBmRateLearner::learn(iterable<int, ShipImportItemData> $items, mixed $asOf): int` — number of rows written.

- [ ] **Step 1: Write the failing tests** (`beforeEach`: `EximFixture::masters()`, `app(ShipHsRepositoryInterface::class)->flush()`; HS `99887766` is not in the fixture):
  - `it('learns a typed rate as a never-reviewed MFN row when the BL is saved')` — save BL (form `pib_date` null, `bl_date` `2026-08-20`) with item `hs_code 99887766, bm_pct 7.5, bm_source MANUAL, bm_override_reason 'Not in master'`; expect one `ShipHsTariff` for `99887766`, `shh_bm_pct_mfn` 7.5, `shh_auto_registered` true, `shh_valid_from` `2026-08-20`, `shh_valid_to` null, `shh_pph_pct` null.
  - `it('resolves the learned rate on the next BL')` — after the above, a new `ShipImportFileInput` with the same HS and `bm_pct null, bm_source null` → `resolveRates` → `bm_pct` 7.5, `bm_source` `MFN`.
  - `it('learns a claimed rate as a preference row and its fallback as the MFN row')` — item with `preference_scheme RCEP`, `country_of_origin CN`, `bm_pct 0`, `bm_pct_fallback 7.5`, `MANUAL` → `ShipHsPreference` (99887766, CN, RCEP, 0, flag true) and `ShipHsTariff` (99887766, 7.5, flag true).
  - `it('never touches a reviewed row')` — `ShipHsTariff::factory()->code('99887766', 5)->create()`; learn 7.5 → row still 5, still one row.
  - `it('updates a never-reviewed row to the latest typed rate')` — `autoRegistered()` row at 5; learn 7.5 → same row (same `shh_sys_id`), 7.5.
  - `it('leaves a deactivated row alone')` — `autoRegistered()` row with `shh_active` false; learn → unchanged, no new row.
  - `it('closes a learned row the day before a later rate starts')` — reviewed row `valid_from 2027-01-01`; learn as of `2026-08-20` → new row `valid_to 2026-12-31`.
  - `it('learns nothing for a claimed rate with no origin country')` — scheme RCEP, origin null → 0 rows written.
  - `it('keeps the last of two different rates typed for one HS on one BL')` — two items 99887766 at 7.5 then 10 → one row, 10.
  - `it('changes nothing when the same BL is saved twice')` — save, save again → still one row, same values.
  - `it('skips an item it cannot learn from without failing the save')` — items with `hs_code '54.02'` and with `bm_pct null` → save `assertHasNoErrors`, 0 learned rows.
  - `it('learns nothing from a rate a master filled in')` — `bm_source MFN` item at 9 for 99887766 → 0 rows.
- [ ] **Step 2:** Run `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipBmRateLearningTest.php` — FAIL.
- [ ] **Step 3: Repository methods.** Query with `newQuery()` (not the cache), matching the key on the normalised code (and upper-cased origin + scheme for preferences). The rules, in order:
  1. A row for the key covering `$asOf` (active or not) exists →
     return null if it is inactive, or not auto-registered, or its rate already equals `$bmPct`;
     otherwise update its rate and return it.
  2. None covers → create one: `valid_from` = `$asOf` date; `valid_to` = (earliest row for the key with `valid_from > $asOf`)'s `valid_from` minus one day, else null; flag true; active true. Return it.
  Do not flush; the learner does.
- [ ] **Step 4: `ShipBmRateLearner::learn()`** — per item: skip unless typed (`MANUAL` or blank source) and `bm_pct !== null`; code = `ShipHsTariff::normalizeCode(filled(hs_code) ? hs_code : hs_code_po)`, skip if null; scheme = `ShipPreferenceSchemeEnum::tryFrom(strtoupper(trim(...)))`.
  Scheme set → skip if `country_of_origin` blank, else `learnPreference(bm_pct)` and, if `bm_pct_fallback !== null`, `learnTariff(bm_pct_fallback)`. No scheme → `learnTariff(bm_pct)`.
  Call `$this->hs->flush()` once if anything was written.
- [ ] **Step 5: Wire into `save()`** — inject `ShipBmRateLearner $rateLearner` in the constructor; after `syncInvoices()` inside the transaction, call `learn()` with every item DTO from `$invoices` and `$header->pib_date ?: $header->bl_date ?: now()->toDateString()` (the date `resolveRates()` reads, `ShipImportFileService.php:990`).
- [ ] **Step 6:** Re-run Step 2 — PASS. Then `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/` — PASS (existing BL tests default to `MFN`, so they learn nothing).
- [ ] **Step 7:** Pint, commit `feat(finance): learn a BM rate typed on an import BL into the HS masters`.

---

### Task 3: BL screen — an edited rate is the user's, and learned rates say so

**Files:**
- Modify: `Modules/Finance/app/Livewire/Transaction/Shipment/ShipImportFileInput.php` (`updatedInvoices()` :487; new `rateIsUnreviewed()`)
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipBmResolver.php` (new `comesFromUnreviewedRow()`)
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipImportFileService.php` (pass-through)
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/partials/_import-file-invoices.blade.php` (:160-164)
- Test: `tests/Feature/Finance/Shipment/ShipImportFileInputTest.php`, `tests/Feature/Finance/Shipment/ShipBmResolverTest.php`

**Interfaces:**
- Consumes: Task 1 columns; repository `tariff()` / `preference()` (cached rows carry the flag).
- Produces: `ShipBmResolver::comesFromUnreviewedRow(ShipImportItemData $item, mixed $asOf = null): bool` — true when `bm_source` is `MFN`/`PREFERENCE` and the row `resolve()` would read for it has the flag set. `ShipImportFileService::rateIsUnreviewed(array $row, array $form): bool` (as-of date as in `resolveRates()`). `ShipImportFileInput::rateIsUnreviewed(int $invoiceIndex, int $itemIndex): bool`.

- [ ] **Step 1: Write the failing tests**
  - `ShipImportFileInputTest`: `it('makes a rate edited by hand a manual one, so Resolve Rates keeps it')` — item resolved to `MFN` 5 (`54023300`); `set('invoices.0.items.0.bm_pct', 7.5)` → `bm_source` `MANUAL`; `call('resolveRates')` → `bm_pct` still 7.5.
  - `ShipImportFileInputTest`: `it('flags a rate that came from a never-reviewed row')` — `ShipHsTariff::factory()->code('99887766', 7.5)->autoRegistered()->create()`; item `99887766` resolved → `assertSee('Never reviewed')`; same with a maintained `54023300` only → `assertDontSee('Never reviewed')`.
  - `ShipBmResolverTest`: `it('tells a rate from a never-reviewed row apart from a maintained one')` — on `comesFromUnreviewedRow()`, MFN item true for learned row, false for maintained, false for a `MANUAL` item.
- [ ] **Step 2:** Run both files — FAIL.
- [ ] **Step 3:** `updatedInvoices()` — when `$key` matches `/^(\d+)\.items\.(\d+)\.bm_pct$/`, set that item's `bm_source` to `MANUAL` (keep any reason). Clearing the field still lets Resolve Rates refill it (null typed rate falls through to the master).
- [ ] **Step 4:** Implement the three `…Unreviewed` methods per Interfaces.
- [ ] **Step 5:** Blade — under the source badge, when `$this->rateIsUnreviewed($index, $itemIndex)`: `<flux:tooltip content="This rate was learned from an earlier BL and nobody has reviewed it in the HS master yet">` around a small `x-ui::badge variant="warning"` reading `Never reviewed`, with a `wire:key`.
- [ ] **Step 6:** Re-run — PASS.
- [ ] **Step 7:** Pint, commit `fix(finance): keep a BM rate edited on an import BL, and mark a learned one`.

---

### Task 4: Docs and full check

**Files:**
- Modify: `Modules/Finance/docs/shipment-control.md` (§8 "BM%" bullet, ~line 415)

- [ ] **Step 1:** Extend the BM% bullet: a typed rate is written to the master on save (MFN, or preference + its fallback when a scheme and origin are set), flagged Never reviewed; a reviewed or deactivated row is never changed by a BL; editing the row by hand clears the flag; editing a rate on the BL makes it manual.
- [ ] **Step 2:** `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/` — PASS.
- [ ] **Step 3:** `ACTIVITY_LOGGER_DB_CONNECTION= php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipBmRateLearningTest.php` — PASS (what CI sees).
- [ ] **Step 4:** Commit `docs(finance): describe BM rates learned from import BLs`.

## Known limit (not in scope)

`ShipBmResolver::resolve()` checks the preference row before the typed rate, so a hand correction on
an item with a scheme is replaced by an existing preference row on the next Resolve Rates. The correction
still reaches the master on save only if Resolve Rates is not run first. Changing that order is a
behaviour change for every claimed item; left for a separate decision.
