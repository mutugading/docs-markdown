# Import BL Audit Trail Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The import BL screen gets the ⓘ audit-trail button provision has, showing who created, last modified, submitted, cleared and amended the BL, and when.

**Architecture:** Six new nullable columns on `ship_import_file` are stamped by `ShipImportFileService::transitionTo()` and `amend()` in the same update that moves the status. The screen builds the trail with the existing `ShipPrintService::auditTrail()` and renders the shared `partials/_audit-trail.blade.php`.

**Tech Stack:** Laravel 12, Livewire 3, Pest 4 (SQLite), Oracle (`oracle_mgthris`).

**Spec:** `.docs-me/superpowers/shipment-import-bl-audit-trail/2026-12-18-import-bl-audit-trail-design.md`

## Global Constraints

- Columns: `sif_submitted_by`, `sif_submitted_at`, `sif_cleared_by`, `sif_cleared_at`, `sif_amended_by`, `sif_amended_at`. `*_by` is `string(30)` nullable holding `(string) (auth()->id() ?? 'SYSTEM')`; `*_at` is `dateTime` nullable, `now()`.
- Trail labels, in this order: `Created`, `Last Modified`, `Submitted (PIB)`, `Cleared`, `Amended`. Steps with no `*_by` are dropped (that is what `ShipPrintService::auditTrail()` already does).
- No backfill: older BLs show only Created and Last Modified.
- Never edit a deployed migration; the new one is guarded with `hasColumn`, uses the `DISABLE_MIGRATIONS` key pattern, has an empty `down()` like the rest of the Finance suite, and must run on SQLite.
- Tests: `php artisan test --parallel --processes=4 --filter=...`; formatting: `vendor/bin/pint --parallel --dirty`.

## Review Focus

- A refused move (Mark Submitted without a 14-char Aju no., Mark Cleared without PIB/SPPB) must stamp nothing — test in Task 1.
- Moving an editable BL back to Draft keeps the Submitted stamp — test in Task 1.
- Amend stamps Amended but leaves Cleared as it was; clearing again re-stamps Cleared — test in Task 1.
- A BL saved before the deploy (no stamps) shows a trail of just Created and Last Modified, no error — test in Task 2.
- The create screen (no saved BL) shows no ⓘ — test in Task 2.

---

### Task 1: Stamp submitted, cleared and amended on the BL

**Files:**
- Create: `Modules/Finance/database/migrations/2026_12_18_120000_add_status_stamps_to_ship_import_file.php`
- Modify: `Modules/Finance/app/Models/MgtHris/Transaction/Shipment/ShipImportFile.php` (`$fillable` after `sif_modified_timestamp`; `casts()` adds the three `*_at` as `datetime`)
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipImportFileService.php` (`transitionTo()` final update ~line 916; `amend()` update ~line 945)
- Test: `tests/Feature/Finance/Shipment/ShipImportFileInputTest.php` (new tests next to the amend tests, ~line 1230)

**Interfaces:**
- Produces: the six columns, filled on the model; Task 2 reads them from `ShipImportFile`.

- [ ] **Step 1: Write the failing tests** (use the existing `savedDraftBl()` helper and the cleared form from `it('can be cleared again after an amend')`)

```php
it('stamps who submitted and cleared a BL, and when', function () {
    $component = savedDraftBl($this, ['aju_no' => '00004030012345', 'pib_no' => '123456', 'pib_date' => '2026-09-05', 'sppb_no' => 'SPPB-001'])
        ->call('transitionTo', 'SUBMITTED_PIB')
        ->call('transitionTo', 'CLEARED');
    $file = ShipImportFile::query()->where('sif_trans_no', $component->get('transNo'))->first();

    expect($file->sif_submitted_by)->toBe((string) $this->user->getKey())
        ->and($file->sif_submitted_at)->not->toBeNull()
        ->and($file->sif_cleared_by)->toBe((string) $this->user->getKey())
        ->and($file->sif_cleared_at)->not->toBeNull()
        ->and($file->sif_amended_by)->toBeNull();
});

it('stamps nothing when a status move is refused', function () {
    // no Aju no. → Mark Submitted refused
    $component = savedDraftBl($this)->call('transitionTo', 'SUBMITTED_PIB');
    $file = ShipImportFile::query()->where('sif_trans_no', $component->get('transNo'))->first();

    expect($file->sif_submitted_by)->toBeNull()->and($file->sif_submitted_at)->toBeNull();
});

it('keeps the submitted stamp when a BL is moved back to draft', function () {
    $component = savedDraftBl($this, ['aju_no' => '00004030012345'])
        ->call('transitionTo', 'SUBMITTED_PIB')
        ->call('transitionTo', 'DRAFT')
        ->assertSet('status', 'DRAFT');
    $file = ShipImportFile::query()->where('sif_trans_no', $component->get('transNo'))->first();

    expect($file->sif_submitted_by)->toBe((string) $this->user->getKey());
});

it('stamps an amend without touching the cleared stamp, and re-stamps clearing after it', function () {
    // travelTo() between moves so the timestamps differ
    // clear at T1 → amend at T2 → assert sif_amended_at == T2 and sif_cleared_at == T1
    // clear again at T3 → assert sif_cleared_at == T3, sif_amended_at still T2
});
```

The last test: build it from `it('can be cleared again after an amend')` with `$this->travelTo(...)` before each call, and compare `->format('Y-m-d H:i')`.

- [ ] **Step 2: Run them and see them fail**

Run: `php artisan test --parallel --processes=4 --filter='stamps|keeps the submitted stamp'`
Expected: FAIL (unknown column / null stamps).

- [ ] **Step 3: Write the migration** — copy the shape of `2026_12_18_110000_add_auto_registered_to_ship_hs_rates.php`: `migrationKey = 'ship_import_file_status_stamps'`; skip if the table is missing; add each column only if `! hasColumn`; header docblock says what the columns are and that older BLs are not backfilled.

- [ ] **Step 4: Add the columns to the model** — `$fillable` and `casts()` (`*_at` → `datetime`).

- [ ] **Step 5: Stamp in the service**
  - `transitionTo()`: the final `$this->files->update($file, [...])` also sets `sif_submitted_by/at` when `$status === SUBMITTED_PIB`, `sif_cleared_by/at` when `$status === CLEARED`. All checks above it stay first, so a refused move writes nothing.
  - `amend()`: the update also sets `sif_amended_by/at`; it does not touch submitted/cleared.
  - Actor: `(string) (auth()->id() ?? 'SYSTEM')`, the same fallback as `StampsShipAudit::shipAuditActor()`.

- [ ] **Step 6: Run the tests**

Run: `php artisan test --parallel --processes=4 --filter=ShipImportFileInputTest`
Expected: all pass, including the existing amend and clear tests.

- [ ] **Step 7: Commit**

```bash
git add Modules/Finance/database/migrations/2026_12_18_120000_add_status_stamps_to_ship_import_file.php Modules/Finance/app/Models/MgtHris/Transaction/Shipment/ShipImportFile.php Modules/Finance/app/Services/Transaction/Shipment/ShipImportFileService.php tests/Feature/Finance/Shipment/ShipImportFileInputTest.php
git commit -m "feat(finance): record who submitted, cleared and amended an import BL"
```

### Task 2: Show the audit trail on the BL screen

**Files:**
- Modify: `Modules/Finance/app/Livewire/Transaction/Shipment/ShipImportFileInput.php` (new computed `auditTrail()`)
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/partials/_import-file-customs.blade.php` (card `action` slot, beside the status badge)
- Modify: `Modules/Finance/docs/shipment-control.md` (import BL section: the columns and the ⓘ)
- Test: `tests/Feature/Finance/Shipment/ShipImportFileInputTest.php`

**Interfaces:**
- Consumes: the six `sif_*` columns from Task 1; `ShipPrintService::auditTrail(array $steps): array` (steps are `label => [by, at]`).
- Produces: `#[Computed] public function auditTrail(): array` → `array<string, array{by: string, at: ?\DateTimeInterface}>`; `[]` when there is no saved BL.

- [ ] **Step 1: Write the failing tests**

```php
it('shows the BL audit trail by login', function () {
    $this->user->forceFill(['hmemd_user_id' => 'AUDITLOGIN'])->save();
    $file = ShipImportFile::factory()->create([
        'sif_created_by' => (string) $this->user->getKey(),
        'sif_cleared_by' => 'SYSTEM',
        'sif_cleared_at' => now(),
    ]);

    Livewire::actingAs($this->user)->test(ShipImportFileInput::class, ['transNo' => $file->sif_trans_no])
        ->assertSee('Audit trail')
        ->assertSeeInOrder(['Created', 'AUDITLOGIN'])
        ->assertSeeInOrder(['Cleared', 'SYSTEM']);
});

it('shows only created and last modified for a BL with no status stamps', function () {
    $file = ShipImportFile::factory()->create(['sif_created_by' => 'SYSTEM', 'sif_modified_by' => 'SYSTEM']);

    $trail = Livewire::actingAs($this->user)->test(ShipImportFileInput::class, ['transNo' => $file->sif_trans_no])
        ->instance()->auditTrail;

    expect(array_keys($trail))->toBe(['Created', 'Last Modified']);
});

it('shows no audit trail on a BL not saved yet', function () {
    Livewire::actingAs($this->user)->test(ShipImportFileInput::class)->assertDontSee('Audit trail');
});
```

- [ ] **Step 2: Run them and see them fail**

Run: `php artisan test --parallel --processes=4 --filter='audit trail'`
Expected: FAIL (no `auditTrail` / "Audit trail" not seen).

- [ ] **Step 3: Implement `auditTrail()`** — mirror `ShipProvisionDetail::auditTrail()`: read `$this->currentFile()`, return `[]` when null, else pass the five labelled steps (`sif_created_by/_timestamp`, `sif_modified_by/_timestamp`, `sif_submitted_by/_at`, `sif_cleared_by/_at`, `sif_amended_by/_at`) to `app(ShipPrintService::class)->auditTrail()`.

- [ ] **Step 4: Render it** — in the customs card's `action` slot, wrap the badge and an `@include('finance::livewire.transaction.shipment.partials._audit-trail', ['trail' => $this->auditTrail])` in a `flex items-center gap-2` div; include only `@if ($transNo)`.

- [ ] **Step 5: Docs** — in `shipment-control.md`'s import BL part, one short paragraph: the six columns, who stamps them (Mark Submitted, Mark Cleared, Amend; latest wins; moving back keeps them), the ⓘ in the Customs documents card, and that BLs moved before this change show only Created and Last Modified.

- [ ] **Step 6: Run the tests and the suite**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment` then `vendor/bin/pint --parallel --dirty`
Expected: all pass; pint `{"result":"pass"}`.

- [ ] **Step 7: Check it in Chrome** — first confirm `DB_HOST=192.168.0.7` (dev) and run `php artisan migrate --path=Modules/Finance/database/migrations/2026_12_18_120000_add_status_stamps_to_ship_import_file.php`. Then on the dev BL 2026000004 (draft): the ⓘ shows Created and Last Modified; after Mark Submitted (needs a 14-char Aju no.) it adds Submitted (PIB). Put the BL back to Draft afterwards and clear the Aju no. if one was typed for the test.

- [ ] **Step 8: Commit**

```bash
git add Modules/Finance/app/Livewire/Transaction/Shipment/ShipImportFileInput.php Modules/Finance/resources/views/livewire/transaction/shipment/partials/_import-file-customs.blade.php Modules/Finance/docs/shipment-control.md tests/Feature/Finance/Shipment/ShipImportFileInputTest.php
git commit -m "feat(finance): show the audit trail on the import BL screen"
```
