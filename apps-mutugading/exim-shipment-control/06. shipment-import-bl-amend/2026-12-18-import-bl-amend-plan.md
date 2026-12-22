# Import BL Amend Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let a holder of `finance-shipment-import-file-amend` reopen a Cleared or Closed import BL back to Submitted (PIB), with an optional reason, and drop the Request Payment button from the BL page.

**Architecture:** A new `ShipImportFileService::amend()` is the only path from Cleared/Closed back to Submitted; `transitionTo()` stays forward-only for a locked BL. The service checks status and permission and writes a `Shipment Control` activity entry. `ShipImportFileInput` gets an Amend button (page header, left of New Provision) and a confirmation modal with an optional reason.

**Tech Stack:** Laravel 12, Livewire 3, Spatie Permission + Activitylog, Pest 4 (SQLite).

**Spec:** `.docs-me/superpowers/shipment-import-bl-amend/2026-12-18-import-bl-amend-design.md`

## Global Constraints

- Permission name: `finance-shipment-import-file-amend`. Granted to **no role** in the seeder (Super Admin gets everything already); handed out by hand.
- Reason: optional, `nullable|string|max:500`; blank/whitespace stored as no reason.
- Amend allowed only from `CLEARED` or `CLOSED`; it always lands in `SUBMITTED_PIB`.
- Activity log name `Shipment Control`, subject the `ShipImportFile`, always written (with or without reason).
- No new status, no new column, no change to `pushCustomsNumbers()` or posted vouchers.
- Remove only the Request Payment **button** from `ship-import-file-input.blade.php`; leave the payment request page and its `?sif=` prefill alone.
- Do not touch or commit the user's uncommitted hunk in `partials/_import-file-customs.blade.php`.
- Tests: `php artisan test --parallel --processes=4 <path>`. Format: `vendor/bin/pint --parallel --dirty`. Read `.github/COMMIT_CONVENTION.md` before committing; scope `finance`.

## Review Focus

1. Stale tab: the BL was already amended by someone else (now Submitted), and Amend is pressed again. Expect a refusal with no second log entry. Test in Task 1 (`refuses to amend a BL that is not cleared or closed`) and Task 2 (`refuses amend on a stale screen`).
2. Calling `amend` directly from the browser without the permission. Expect the call to be refused and the status unchanged. Test in Task 2.
3. A reason of only spaces. Expect it to be logged as no reason (`reason` null), not `"   "`. Test in Task 1.
4. After an amend, the screen must be editable straight away: Save is visible, the checklist is unlocked (`ship-import-status-changed` is dispatched), and Mark Cleared works again. Test in Task 2.
5. A Closed BL amends to Submitted too, not to Cleared. Covered by the Task 1 dataset.

---

### Task 1: Permission, enum helper and `amend()` service

**Files:**
- Create: `Modules/Finance/database/migrations/2026_12_18_100000_add_shipment_import_file_amend_permission.php`
- Modify: `Modules/Finance/database/seeders/Shipment/ShipmentRolesAndPermissionsSeeder.php` (new const `IMPORT_FILE_AMEND_PERMISSION`, added to `allPermissions()`, no role grant)
- Modify: `Modules/Finance/app/Enums/Transaction/Shipment/ShipImportFileStatusEnum.php`
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipImportFileService.php`
- Test: `tests/Feature/Finance/Shipment/ShipImportFileInputTest.php` (new section `// --- amending a cleared BL ---`), `tests/Feature/Finance/Shipment/ShipmentPermissionSeederTest.php` (seeded, not granted to any Exim/Finance role)

**Interfaces:**
- Produces: `ShipImportFileStatusEnum::isAmendable(): bool` (true for CLEARED, CLOSED)
- Produces: `ShipImportFileService::AMEND_PERMISSION = 'finance-shipment-import-file-amend'`
- Produces: `ShipImportFileService::amend(ShipImportFile $file, ?string $reason = null): ShipImportFile`, which throws `DomainException` when the status is not amendable, `AuthorizationException` when `auth()->user()` lacks the permission. It sets `sif_status = SUBMITTED_PIB` through `$this->files->update()` inside `$this->files->transaction()`, then logs `activity('Shipment Control')->performedOn($file)->causedBy(auth()->user())->withProperties(['from' => <old value>, 'to' => 'SUBMITTED_PIB', 'reason' => <trimmed or null>])->log("Amended BL {$file->sif_trans_no}: {$from->label()} → Submitted (PIB)")`.

- [ ] **Step 1: Write the failing tests** (query the log through `Modules\Core\Models\MgtHris\Master\Logs\ActivityLog`, never Spatie's model)

```php
it('amends a locked BL back to Submitted and logs the reason', function (ShipImportFileStatusEnum $from) {
    $file = ShipImportFile::factory()->cleared(1000, 2000)->status($from)->create();
    $this->user->givePermissionTo('finance-shipment-import-file-amend');
    $this->actingAs($this->user);

    $amended = app(ShipImportFileService::class)->amend($file, '  PIB no. typo  ');

    expect($amended->sif_status)->toBe(ShipImportFileStatusEnum::SUBMITTED_PIB);
    $log = ActivityLog::query()->where('log_name', 'Shipment Control')
        ->where('subject_type', ShipImportFile::class)->where('subject_id', $file->getKey())->latest('id')->first();
    expect($log->properties['from'])->toBe($from->value)
        ->and($log->properties['to'])->toBe('SUBMITTED_PIB')
        ->and($log->properties['reason'])->toBe('PIB no. typo');
})->with(['cleared' => ShipImportFileStatusEnum::CLEARED, 'closed' => ShipImportFileStatusEnum::CLOSED]);

it('logs a blank amend reason as none', function () { /* reason '   ' → properties['reason'] null, entry still written */ });

it('refuses to amend a BL that is not cleared or closed', function (ShipImportFileStatusEnum $status) {
    // permission held; amend() throws DomainException; status unchanged; no 'Amended BL' log entry
})->with(['draft' => ShipImportFileStatusEnum::DRAFT, 'estimated' => ShipImportFileStatusEnum::ESTIMATED, 'submitted' => ShipImportFileStatusEnum::SUBMITTED_PIB]);

it('refuses to amend without the amend permission', function () {
    // cleared BL, $this->user without the permission → AuthorizationException; still CLEARED
});
```

Seeder test: after seeding, `Permission::where('name', 'finance-shipment-import-file-amend')->exists()` is true and none of `Exim - Import`, `Exim - Export`, `Exim - Sales`, `Exim - Purchase`, `Finance` has it.

- [ ] **Step 2: Run and see them fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipImportFileInputTest.php tests/Feature/Finance/Shipment/ShipmentPermissionSeederTest.php`
Expected: FAIL (`amend` undefined / permission missing).

- [ ] **Step 3: Implement**
- Migration: copy `2026_12_03_*_add_shipment_voucher_clear_permission.php` exactly. Use migration key `shipment_import_file_amend_permission`, `Permission::findOrCreate('finance-shipment-import-file-amend', 'web')`, and an empty `down()`.
- Seeder const with a docblock ("reopening a cleared BL; handed out by hand, like voucher-clear"), and add it to `allPermissions()`.
- Enum `isAmendable()`. Update the enum class docblock: "Cleared is the line … except an amend".
- Service `amend()` per the Interfaces block. Check the permission with `auth()->user()?->can(self::AMEND_PERMISSION)`, otherwise `throw new AuthorizationException('You may not amend a cleared BL.')`. Re-read the status from the passed model (the caller passes a fresh one). Update the `transitionTo()` docblock to point at `amend()` as the only way back.

- [ ] **Step 4: Run the tests and see them pass** (same command). Expected: PASS, including the existing lock tests.

- [ ] **Step 5: Commit** `feat(finance): let a cleared import BL be amended back to submitted`

---

### Task 2: Amend button and modal; drop Request Payment; docs

**Files:**
- Modify: `Modules/Finance/app/Livewire/Transaction/Shipment/ShipImportFileInput.php`
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/ship-import-file-input.blade.php`
- Modify: `Modules/Finance/docs/shipment-control.md` (§3.3 lock paragraph, add the amend rule; permissions table, add `import-file-amend`; front office note that it is held by no role)
- Test: `tests/Feature/Finance/Shipment/ShipImportFileInputTest.php`

**Interfaces:**
- Consumes: `ShipImportFileService::amend()`, `ShipImportFileService::AMEND_PERMISSION`, `ShipImportFileStatusEnum::isAmendable()`
- Produces: Livewire `public bool $showAmendModal = false; public string $amendReason = '';`, `public function canAmend(): bool` (saved BL exists, its saved status `isAmendable()`, and the user can amend), `public function amend(): void`

- [ ] **Step 1: Write the failing tests**

```php
it('shows Amend left of New Provision only to an amend holder on a locked BL', function () {
    $file = ShipImportFile::factory()->cleared(1000, 2000)->create();
    $this->user->givePermissionTo(['finance-shipment-import-file-amend', 'finance-shipment-provision-create']);

    Livewire::actingAs($this->user)->test(ShipImportFileInput::class, ['transNo' => $file->sif_trans_no])
        ->assertSeeInOrder(['btn-amend', 'btn-new-provision']);
});
// + without the permission: assertDontSeeHtml('btn-amend'); on a Submitted BL with the permission: assertDontSeeHtml('btn-amend')

it('amends from the screen and unlocks it', function () {
    // holder; ->set('amendReason', 'Customs reassessed BM')->call('amend')
    // ->assertSet('status', 'SUBMITTED_PIB')->assertSet('showAmendModal', false)
    // ->assertDispatched('ship-import-status-changed')->assertDispatched('butter-success')
    // ->assertSeeHtml('wire:click="save"'); DB status SUBMITTED_PIB
});

it('refuses amend called directly without the permission', function () {
    // ->call('amend')->assertNotDispatched('butter-success'); DB still CLEARED
});

it('refuses amend on a stale screen', function () {
    // holder opens cleared BL; DB row updated to SUBMITTED_PIB behind it; ->call('amend')
    // ->assertNotDispatched('butter-success'); exactly zero 'Amended BL' log entries
});

it('rejects an amend reason over 500 characters', function () {
    // ->set('amendReason', str_repeat('x', 501))->call('amend')->assertHasErrors(['amendReason' => 'max'])
});

it('no longer offers Request Payment on the BL page', function () {
    // saved BL, user with finance-shipment-payment-request-create → assertDontSee('Request Payment')
});

it('can be cleared again after an amend', function () { /* amend, then call('transitionTo', 'CLEARED') → CLEARED */ });
```

- [ ] **Step 2: Run and see them fail**: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipImportFileInputTest.php`

- [ ] **Step 3: Implement**
- `amend()`: `$this->validate(['amendReason' => ['nullable', 'string', 'max:500']])`. Read `currentFile()` fresh. On success, set `$this->status` and `$this->showAmendModal = false`, reset `amendReason`, dispatch `butter-success` ("BL amended back to Submitted (PIB). It can be edited again.") and `ship-import-status-changed`. On `DomainException`/`AuthorizationException`, close the modal and call `toastError($e->getMessage())`. On `Throwable`, `report()` it and toast "Failed to amend the BL.".
- Blade header: inside `@if (filled($form['sys_id'] ?? null))`, **before** the New Provision `@can`, add `@if ($this->canAmend())` with a `variant="warning-soft"` button, `icon="fas fa-unlock"`, `size="sm"`, `collapse`, `wire:key="btn-amend"`, `wire:click="$set('showAmendModal', true)"`, labelled "Amend", inside a `flux:tooltip` saying "Reopen this cleared BL for correction".
- Delete the whole `@can('finance-shipment-payment-request-create')` block (`btn-request-payment`) and update the comment above it to "hands itself to the provision screen".
- Modal: `<x-ui::modal.confirmation wire:model="showAmendModal" variant="warning">` modelled on the delete modal. Title "Amend BL {bl_no}?". Content: it goes back to Submitted (PIB) and can be edited; it must be marked Cleared again; changed PIB/SPPB numbers are copied to its provisions on save; posted vouchers are not changed. Add `<x-ui::form.textarea wire:model="amendReason" id="amend_reason" rows="3" maxlength="500" />` with a "Reason (optional)" label, shaped like the `voidReason` box in `Modules/Finance/resources/views/livewire/master/sales-control/min-price-manager.blade.php:60`. Footer: Cancel, then Amend with a spinner on `wire:target="amend"`. Wrap the modal in `@if ($this->canAmend())`.
- Docs as listed under Files.

- [ ] **Step 4: Run the tests and see them pass**: same command, then the whole folder `tests/Feature/Finance/Shipment/` (it catches any test that expected Request Payment). Expected: PASS.

- [ ] **Step 5: Format and commit.** Run `vendor/bin/pint --parallel --dirty`. Stage only this task's files; leave `_import-file-customs.blade.php` unstaged. Commit `feat(finance): add an Amend button to a cleared import BL, drop Request Payment from it`.
