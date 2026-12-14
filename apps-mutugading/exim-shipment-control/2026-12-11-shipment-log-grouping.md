# Shipment Log Grouping Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every Shipment / Exim activity-log row carries its document number, every multi-row write shares one `batch_uuid`, and the Activity Log Monitor can show one batch.

**Architecture:** A Finance model trait `LogsShipDocument` implements Spatie's `tapActivity()` to stamp `properties.document` and append ` on {doc}` to the description. The 7 Shipment repositories' `transaction()` open a Spatie `LogBatch` around the DB transaction. Core's `ActivityLogMonitor` gains a `batch` URL filter and a link in the detail modal.

**Tech Stack:** Laravel 12, Livewire 3, spatie/laravel-activitylog 4, Pest 4 (SQLite).

**Spec:** `.docs-me/superpowers/exim-shipment-control/2026-12-11-shipment-log-grouping-design.md`

## Global Constraints

- Log names stay `Shipment Control` and `Exim Front Office`; do not change `$logName`, `$logDisplayName`, `$logIdentifier`.
- Property key is exactly `document`; description suffix is exactly ` on {document}`.
- `ShipBimTemplate` is out of scope.
- No new migration: `batch_uuid` already exists (`database/migrations/2025_11_06_090018_add_batch_uuid_column_to_activity_log_table.php`).
- Tests query logs via `Modules\Core\Models\MgtHris\Master\Logs\ActivityLog`, never Spatie's `Activity`.
- Run tests: `php artisan test --parallel --processes=4 <path>`; also once with `ACTIVITY_LOGGER_DB_CONNECTION= ` prefix to match CI. Format: `vendor/bin/pint --parallel --dirty`.
- Read `.github/COMMIT_CONVENTION.md` before the first commit. Never push.

## Review Focus

1. **A write throws inside `transaction()`** → the batch must close; the next write gets a new `batch_uuid`, not the dead one (test in Task 3).
2. **Parent has no number** (null FK, parent missing, header not yet numbered) → no `document` key, no ` on ` suffix, no exception (test in Task 1).
3. **Header row** whose description already contains its number → suffix not added twice (test in Task 1).
4. **Nested `transaction()` calls** (a service calling a second repository inside a save) → one shared `batch_uuid` (test in Task 3).
5. **Two saves in one request** → different `batch_uuid`s, and the document memo from the first save does not leak into the second (test in Task 3).

---

### Task 1: `LogsShipDocument` trait on Provision and Settlement models

**Files:**
- Create: `Modules/Finance/app/Models/Concerns/LogsShipDocument.php`
- Modify: `Modules/Finance/app/Models/MgtHris/Transaction/Shipment/ShipProvision.php`, `ShipProvisionInvoice.php`, `ShipProvisionDoc.php`, `ShipProvisionContainer.php`, `ShipProvisionCost.php`, `ShipBill.php`, `ShipBillInvoice.php`, `ShipBillDoc.php`, `ShipBillContainer.php`, `ShipBillCost.php`
- Test: `tests/Feature/Finance/Shipment/ShipActivityLogDocumentTest.php`

**Interfaces:**
- Produces:
  - `trait LogsShipDocument` with
    - `abstract public function logDocumentNumber(): ?string;`
    - `public function tapActivity(\Spatie\Activitylog\Contracts\Activity $activity, string $eventName): void`
    - `protected function rememberDocument(string $memoKey, \Closure $resolve): ?string`
  - Every in-scope model `use LogsShipDocument;` and implements `logDocumentNumber()`.

- [x] **Step 1: Write the failing tests** (use the shipment factories, e.g. `ShipBill::factory()`, `ShipBillInvoice::factory()`, `ShipBillCost::factory()`; `ShipmentFixture::masters()` in `beforeEach` if FKs need masters)

```php
it('stamps the settlement number on a cost line change', function () {
    $bill = ShipBill::factory()->create(['stl_trans_no' => '2026000123']);
    $invoice = ShipBillInvoice::factory()->for($bill, 'bill')->create();
    $cost = ShipBillCost::factory()->for($invoice, 'invoice')->create(['stc_activity_code' => 'FRT']);

    $cost->update(['stc_rate' => 999]);

    $log = ActivityLog::query()->where('subject_type', ShipBillCost::class)->where('event', 'updated')->latest('id')->first();
    expect($log->properties['document'])->toBe('2026000123')
        ->and($log->description)->toEndWith("on 2026000123");
});

it('stamps the provision number on an invoice created in a save', /* save a provision with one invoice via ShipProvisionService (copy exportProvisionForm shape from ShipProvisionServiceTest), assert the ShipProvisionInvoice 'created' row has properties.document === $provision->spv_trans_no */);

it('does not repeat the number on the header row', function () {
    $bill = ShipBill::factory()->create(['stl_trans_no' => '2026000124']);
    $log = ActivityLog::query()->where('subject_type', ShipBill::class)->where('subject_id', $bill->getKey())->first();
    expect(substr_count($log->description, '2026000124'))->toBe(1)
        ->and($log->properties['document'])->toBe('2026000124');
});

it('logs without a number when the parent cannot be found', function () {
    $cost = ShipBillCost::factory()->create(['stc_sti_sys_id' => 987654321]); // no such invoice
    $log = ActivityLog::query()->where('subject_type', ShipBillCost::class)->latest('id')->first();
    expect($log->properties->has('document'))->toBeFalse()
        ->and($log->description)->not->toContain(' on ');
});
```

(If the factory can't create an orphan because of an FK on SQLite, set the FK with `saveQuietly()` first, then `update()` a logged field.)

- [x] **Step 2: Run and confirm they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipActivityLogDocumentTest.php`
Expected: FAIL (no `document` key).

- [x] **Step 3: Implement the trait**

`tapActivity`: `$doc = $this->logDocumentNumber()`; if empty, return. Otherwise `$activity->properties = $activity->properties->put('document', $doc)`; append `" on {$doc}"` to `$activity->description` only when the description doesn't already contain `$doc`.

`rememberDocument`: when `LogBatch::isOpen()` (`app(\Spatie\Activitylog\LogBatch::class)`), memoise `$resolve()` in a static array keyed by `batchUuid` then `$memoKey` (drop the array when the uuid differs from the stored one; never memoise `null`). When no batch is open, just call `$resolve()`.

- [x] **Step 4: Implement `logDocumentNumber()` on the 10 models**

Headers return their own column: `ShipProvision` → `spv_trans_no`, `ShipBill` → `stl_trans_no`.
Children use `rememberDocument('<parent short>:'.<FK column of the belongsTo>, fn () => <relation path>)`:
- `ShipProvisionInvoice/Doc/Container` → `$this->provision?->spv_trans_no`
- `ShipProvisionCost` → `$this->invoice?->provision?->spv_trans_no` (memo key on the invoice FK)
- `ShipBillInvoice/Doc/Container` → `$this->bill?->stl_trans_no`
- `ShipBillCost` → `$this->invoice?->bill?->stl_trans_no` (memo key on the invoice FK)

`ShipProvisionInvoice` has relation `provision`, `ShipBillInvoice` has `bill` already; read the FK name from each `belongsTo()`.

- [x] **Step 5: Run the test file and the existing shipment suite**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment`
Expected: all PASS. Then again prefixed with `ACTIVITY_LOGGER_DB_CONNECTION= `.

- [x] **Step 6: Pint and commit** — done in `9dc59583c`

```bash
vendor/bin/pint --parallel --dirty
git add Modules/Finance/app/Models tests/Feature/Finance/Shipment/ShipActivityLogDocumentTest.php
git commit -m "feat(finance): shipment control logs carry their document number"
```

---

### Task 2: Exim Front Office models

**Files:**
- Modify (same folder): `ShipBim.php`, `ShipBimNotify.php`, `ShipBimCarrierRule.php`, `ShipBimFreightHistory.php`, `ShipExportSi.php`, `ShipExportSiBim.php`, `ShipExportSiContainer.php`, `ShipExportSiCost.php`, `ShipExportSiDoc.php`, `ShipExportSiEdn.php`, `ShipImportFile.php`, `ShipImportContainer.php`, `ShipImportDoc.php`, `ShipImportInvoice.php`, `ShipImportItem.php`, `ShipPaymentRequest.php`
- Test: `tests/Feature/Finance/Shipment/ShipActivityLogDocumentTest.php`

**Interfaces:**
- Consumes: `LogsShipDocument` (Task 1).

- [x] **Step 1: Write the failing tests**

```php
it('stamps the import file number on an item, two hops up', function () {
    $file = ShipImportFile::factory()->create(['sif_trans_no' => 'IMP-0007', 'sif_bl_no' => 'BL-1']);
    $invoice = ShipImportInvoice::factory()->for($file, 'file')->create();
    $item = ShipImportItem::factory()->for($invoice, 'invoice')->create();
    $item->update(['sit_item_code' => 'CHANGED']);   // any logged field

    $log = ActivityLog::query()->where('subject_type', ShipImportItem::class)->latest('id')->first();
    expect($log->properties['document'])->toBe('IMP-0007');
});

it('stamps the import file number on the header, which is named by its BL', /* create ShipImportFile, assert its 'created' row: properties.document === sif_trans_no and description ends "on {sif_trans_no}" */);

it('stamps the SI number on an SI cost line', /* ShipExportSi ses_trans_no='SI-0001' → ShipExportSiCost row has document 'SI-0001' */);

it('stamps the BIM number on a notify party', /* ShipBim sbm_esc_no='ESC-1' → ShipBimNotify row has document 'ESC-1' */);
```

- [x] **Step 2: Run, confirm FAIL**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipActivityLogDocumentTest.php`

- [x] **Step 3: Implement `logDocumentNumber()` with `use LogsShipDocument;`**

Headers: `ShipBim` → `sbm_esc_no`, `ShipExportSi` → `ses_trans_no`, `ShipImportFile` → `sif_trans_no`, `ShipPaymentRequest` → `spr_trans_no`.
Children:
- `ShipBimNotify/CarrierRule/FreightHistory` → `$this->bim?->sbm_esc_no`
- `ShipExportSiBim/Container/Cost/Doc/Edn` → `$this->si?->ses_trans_no`
- `ShipImportContainer/Doc/Invoice` → `$this->file?->sif_trans_no`
- `ShipImportItem` → `$this->invoice?->file?->sif_trans_no` (memo key on the invoice FK)

- [x] **Step 4: Run the shipment suite (both connection settings)**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment`
Expected: PASS.

- [x] **Step 5: Pint and commit** — done in `3c5b8136b`

```bash
git commit -m "feat(finance): exim front office logs carry their document number"
```

---

### Task 3: One batch per repository transaction

**Files:**
- Modify: `transaction()` in `Modules/Finance/app/Repositories/Transaction/Shipment/` → `EloquentShipProvisionRepository.php:299`, `EloquentShipBillRepository.php:141`, `EloquentShipBimRepository.php:186`, `EloquentShipExportSiRepository.php:152`, `EloquentShipImportFileRepository.php:110`, `EloquentShipImportDocRepository.php:78`, `EloquentShipPaymentRequestRepository.php:91`
- Create: `Modules/Finance/app/Repositories/Concerns/RunsInLogBatch.php`
- Test: `tests/Feature/Finance/Shipment/ShipActivityLogBatchTest.php`

**Interfaces:**
- Produces: `trait RunsInLogBatch { protected function inLogBatch(callable $callback): mixed }`; each repository's `transaction()` becomes `return $this->inLogBatch(fn () => $this->model->getConnection()->transaction($callback));`

- [x] **Step 1: Write the failing tests**

```php
it('gives every row of one provision save the same batch', function () {
    $provision = app(ShipProvisionService::class)->save(/* form with 2 invoices × 1 line, as in ShipProvisionServiceTest "rolls the line amounts up" */);
    $batches = ActivityLog::query()->whereIn('subject_type', [ShipProvision::class, ShipProvisionInvoice::class, ShipProvisionCost::class])
        ->pluck('batch_uuid')->unique();
    expect($batches)->toHaveCount(1)->and($batches->first())->not->toBeNull();
});

it('gives two saves two batches', /* save two provisions; their header rows' batch_uuid differ; each provision's invoice rows carry their own spv_trans_no */);

it('closes the batch when the save throws', function () {
    $repo = app(ShipProvisionRepositoryInterface::class);
    expect(fn () => $repo->transaction(fn () => throw new RuntimeException('boom')))->toThrow(RuntimeException::class);
    expect(app(\Spatie\Activitylog\LogBatch::class)->isOpen())->toBeFalse();
});

it('joins the outer batch on a nested transaction', function () {
    $outer = app(ShipProvisionRepositoryInterface::class);
    $inner = app(ShipBillRepositoryInterface::class);
    $uuids = $outer->transaction(fn () => [app(LogBatch::class)->getUuid(), $inner->transaction(fn () => app(LogBatch::class)->getUuid())]);
    expect($uuids[0])->not->toBeNull()->toBe($uuids[1]);
});
```

(Read each repository interface's real name from `Modules/Finance/app/Interfaces/Transaction/Shipment/`.)

- [x] **Step 2: Run, confirm FAIL**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipActivityLogBatchTest.php`

- [x] **Step 3: Implement `inLogBatch()`**

`startBatch()`, run the callback, `endBatch()` in `finally`. Do not use `withinBatch()` (it skips `endBatch()` on an exception, so a queue worker would carry the open batch into the next job). Wire it into the 7 `transaction()` methods.

- [x] **Step 4: Run the shipment suite (both connection settings)**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment`

- [x] **Step 5: Pint and commit** — done in `f21d4df8d`

```bash
git commit -m "feat(finance): group each shipment save into one activity log batch"
```

---

### Task 4: Batch filter in the Activity Log Monitor

**Files:**
- Modify: `Modules/Core/app/Livewire/Master/Core/ActivityLogMonitor.php`
- Modify: `Modules/Core/resources/views/livewire/master/core/activity-log-monitor.blade.php` (detail modal footer, ~line 269; filter bar near line 40)
- Test: `tests/Feature/Core/ActivityLogMonitorBatchTest.php`

**Interfaces:**
- Produces: `#[Url(as: 'batch', except: '')] public string $batch = '';` and `public function showBatch(string $uuid): void`.

- [x] **Step 1: Write the failing tests**

```php
it('shows only the rows of one batch', function () {
    // two activity rows with batch_uuid 'b-1', one with 'b-2', via activity()->tap(fn ($a) => $a->batch_uuid = ...)->log(...)
    Livewire::test(ActivityLogMonitor::class)
        ->set('batch', 'b-1')
        ->assertViewHas('activities', fn ($p) => $p->total() === 2);
});

it('opens a batch from the detail modal', function () {
    Livewire::test(ActivityLogMonitor::class)
        ->call('viewDetail', $rowWithBatchB1->id)
        ->assertSee('Show all changes from this save')
        ->call('showBatch', 'b-1')
        ->assertSet('batch', 'b-1')
        ->assertSet('showDetailModal', false);
});

it('clears the batch on reset', fn () => Livewire::test(ActivityLogMonitor::class)->set('batch', 'b-1')->call('resetFilters')->assertSet('batch', ''));
```

(`activities` is a computed property — if `assertViewHas` can't reach it, assert with `->instance()->activities->total()`.)

- [x] **Step 2: Run, confirm FAIL**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/ActivityLogMonitorBatchTest.php`

- [x] **Step 3: Implement**

- `activities()`: `if ($this->batch !== '') $query->where('batch_uuid', $this->batch);`
- Add `'batch'` to the `updated()` list and to `resetFilters()`.
- `showBatch($uuid)`: set `batch`, close the modal, `resetPage()`, `unset($this->activities)`.
- Modal footer: when the selected row has `batch_uuid`, a secondary `x-ui::button.index` "Show all changes from this save" with `wire:click="showBatch('{{ $a->batch_uuid }}')"` left of Close.
- Filter bar: when `$batch` is set, a small dismissible badge "One save only" with `wire:click="$set('batch', '')"`, so the user sees why the list is short.

- [x] **Step 4: Run Core + shipment tests** (Core 157 passed, Shipment 1554 passed, both connection settings)

Run: `php artisan test --parallel --processes=4 tests/Feature/Core tests/Feature/Finance/Shipment`
Expected: PASS.

- [x] **Step 5: Check in the browser** — 2026-12-12 on dev Oracle. No dev draft could be saved through the form (required fields empty), so the two saves were made in tinker through `ShipProvisionRepository::transaction()` on IMPROV-2026001204 (rates +1, then back); the monitor part was checked in Chrome.

Save a settlement with two changed lines, open Activity Logs, search the settlement number: header + line rows listed, each with old/new. Open one, click "Show all changes from this save": only that save's rows.

- [x] **Step 6: Pint and commit** — done in `6e5afa4a3`

```bash
git commit -m "feat(core): activity log monitor shows all changes from one save"
```
