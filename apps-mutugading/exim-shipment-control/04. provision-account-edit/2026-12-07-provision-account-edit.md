# Provision Account Edit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Finance changes cost-line accounts on a Submitted provision from the detail page and can no longer submit, revoke or confirm a provision that Exim has not submitted.

**Architecture:** Three small changes on the existing provision workflow. A permission migration takes `-provision-submit` off the `Finance` role (revoke shares that permission). `ShipProvisionWorkflowService::confirm()` refuses anything that isn't Submitted. A new `changeAccounts()` on the same service backs a modal on `ShipProvisionDetail`. Bills, and the `ShipWorkflowActionEnum` they share, are not touched.

**Tech Stack:** Laravel 12, Livewire 3, Pest 4 (SQLite), Spatie Permission, UI-module Blade components.

**Spec:** `.docs-me/superpowers/exim-shipment-control/2026-12-07-provision-account-edit-design.md`

## Global Constraints

- Gate for changing accounts = `finance-shipment-provision-confirm`. No new permission.
- Editable columns: `spc_expense_main_acnt`, `spc_expense_sub_acnt`, `spc_provision_acnt`. Nothing else.
- Accounts can change only while `spv_status === ShipStatusEnum::SUBMITTED`.
- `spv_submitted_by` / `spv_submitted_at` must never change because of this feature.
- Leave `ShipWorkflowActionEnum` alone; `ShipBillWorkflowService` still confirms from Draft/Amended.
- No `wire:navigate`. Escape all output. Tests: `php artisan test --parallel --processes=4 <path>`. Pint: `vendor/bin/pint --parallel --dirty`.
- Commits follow `.github/COMMIT_CONVENTION.md`, scope `finance`. Never push.

## Review Focus

1. **A cost id from another provision posted into `changeAccounts`** — it must be ignored, never written. → test in Task 3.
2. **Blank expense main or provision account submitted** — refuse it ("required"). Confirm would fail later anyway, so it should fail at save. A blank expense **sub** is allowed. → test in Task 3.
3. **An account typed with surrounding spaces or in lower case** — trim it before the ERP check and the write, so `" 404004 "` saves as `404004`. → test in Task 3.
4. **Saving with nothing changed** — no write and no activity-log entry; the toast still says it saved. → test in Task 3.
5. **The Confirm button on a Draft/Amended provision** for a user who still has `-confirm` — hidden on the page, and refused by the service if called directly. → tests in Task 2.

---

### Task 1: Take provision submit/revoke away from Finance

**Files:**
- Create: `Modules/Finance/database/migrations/2026_12_07_100000_revoke_provision_submit_from_finance.php`
- Modify: `Modules/Finance/database/seeders/Shipment/ShipmentRolesAndPermissionsSeeder.php` (the `Finance` grant in `run()`)
- Test: `tests/Feature/Finance/Shipment/ShipmentPermissionSeederTest.php`

**Interfaces:**
- Produces: the `Finance` role without `finance-shipment-provision-submit`; Super Admin and `Exim - Import` / `Exim - Export` keep it.

- [ ] **Step 1: Write the failing test** in `ShipmentPermissionSeederTest.php`:

```php
it('leaves provision submit and revoke to Exim, not Finance', function () {
    $finance = Role::findByName('Finance', 'web');

    expect($finance->hasPermissionTo('finance-shipment-provision-submit'))->toBeFalse()
        ->and($finance->hasPermissionTo('finance-shipment-provision-confirm'))->toBeTrue()
        ->and($finance->hasPermissionTo('finance-shipment-bill-submit'))->toBeTrue()
        ->and(Role::findByName('Exim - Import', 'web')->hasPermissionTo('finance-shipment-provision-submit'))->toBeTrue()
        ->and(Role::findByName('Super Admin', 'web')->hasPermissionTo('finance-shipment-provision-submit'))->toBeTrue();
});
```

- [ ] **Step 2: Run it.** `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipmentPermissionSeederTest.php` → the new test FAILS.
- [ ] **Step 3: Seeder.** Give Finance `array_diff(self::SHIPMENT_PERMISSIONS, ['finance-shipment-provision-submit'])` plus the two payment-request permissions it already gets. Add a one-line comment saying why: Exim submits, Finance only confirms. Leave `allPermissions()` alone.
- [ ] **Step 4: Migration.** Copy the shape of `2026_11_12_130000_restrict_min_price_print_to_signer.php`. Use `$migrationKey = 'revoke_provision_submit_from_finance'`, `PERMISSION = 'finance-shipment-provision-submit'`, `ROLES = ['Finance']`. `up()` revokes it and `down()` grants it back. It must be idempotent and skip the change if the permission row doesn't exist.
- [ ] **Step 5: Run the seeder test file again** → PASS, including the existing `grants the shipment permissions to Super Admin and Finance` test.
- [ ] **Step 6: Commit** `feat(finance): stop Finance submitting or revoking shipment provisions`

### Task 2: Confirm only a Submitted provision

**Files:**
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipProvisionWorkflowService.php` (`confirm()`)
- Modify: `Modules/Finance/app/Livewire/Transaction/Shipment/ShipProvisionDetail.php` (`allowed()`)
- Test: `tests/Feature/Finance/Shipment/ShipProvisionWorkflowTest.php`, `tests/Feature/Finance/Shipment/ShipProvisionPagesTest.php`, `tests/Feature/Finance/Shipment/ShipEmklCommitmentTest.php`

**Interfaces:**
- Produces: `confirm(ShipProvision)` throws `DomainException` containing `must be submitted before it is confirmed` unless the status is `SUBMITTED`. `confirmAndPost()` inherits that.

- [ ] **Step 1: Write the failing tests** in `ShipProvisionWorkflowTest.php`:

```php
it('confirms a provision only once it has been submitted', function (ShipStatusEnum $status) {
    expect(fn () => $this->workflow->confirm(shipExport(['spv_status' => $status])))
        ->toThrow(DomainException::class, 'must be submitted before it is confirmed');
})->with([ShipStatusEnum::DRAFT, ShipStatusEnum::AMENDED]);
```

In `ShipProvisionPagesTest.php`: a Draft `ShipmentFixture::exportProvision()` on `ShipProvisionDetail` gives `->assertDontSee('wire:click="confirm"', false)`, and after `->call('submit')` gives `->assertSee('wire:click="confirm"', false)`.

- [ ] **Step 2: Run both files** → the new tests FAIL.
- [ ] **Step 3: In `confirm()`,** after `assertCan`, throw `DomainException("{$provision->workflowLabel()} must be submitted before it is confirmed.")` when `$provision->workflowStatus() !== ShipStatusEnum::SUBMITTED`. In `ShipProvisionDetail::allowed()`, force `confirm` to false unless the status is `SUBMITTED`. That's one extra condition in the map; the enum stays as it is.
- [ ] **Step 4: Fix existing provision tests that confirm a draft.** Wrap each fixture in `$this->workflow->submit(...)` (in `ShipEmklCommitmentTest::committedAndConfirmed()`, use `app(ShipProvisionWorkflowService::class)->submit(...)`). Expect about 27 call sites in `ShipProvisionWorkflowTest.php`. A test that deliberately breaks a line before confirming must break it after the submit, because submit validates too: change the line, then set `spv_status` to SUBMITTED directly with `->update(...)` instead of calling `submit`. Change the `['confirm', 0|1, ...]` rows of the state-table dataset only if they now fail. They test `ShipStatusService::can()`, which stays as it is, so they should keep passing.
- [ ] **Step 5: Run** `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment` → all PASS (bill tests unchanged).
- [ ] **Step 6: Commit** `feat(finance): confirm a shipment provision only after Exim submits it`

### Task 3: `changeAccounts()` on the workflow service

**Files:**
- Modify: `Modules/Finance/app/Services/Transaction/Shipment/ShipProvisionWorkflowService.php`
- Test: `tests/Feature/Finance/Shipment/ShipProvisionWorkflowTest.php`

**Interfaces:**
- Produces:
  - `public function changeAccounts(ShipProvision $provision, array $lines): ShipProvision`, where `$lines` is `array<int|string, array{expense_main_acnt: ?string, expense_sub_acnt: ?string, provision_acnt: ?string}>` keyed by `spc_sys_id`. It returns the refreshed provision with its children.
  - `public function canChangeAccounts(ShipProvision $provision): bool`. This is the same gate without the write, for the page.

- [ ] **Step 1: Write the failing tests** (a `describe('change accounts')` block; `$submitted = $this->workflow->submit(shipExport())`; `$cost = $submitted->invoices->first()->costs->first()`):

```php
it('changes a line’s accounts on a submitted provision and keeps the submitter', function () {
    $submitted = $this->workflow->submit(shipExport());
    $by = $submitted->spv_submitted_by;
    $cost = $submitted->invoices->first()->costs->first();

    $this->actingAs(shipWorkflowUser(only: ['confirm']));
    app(ShipProvisionWorkflowService::class)->changeAccounts($submitted, [
        $cost->spc_sys_id => ['expense_main_acnt' => ' 404010 ', 'expense_sub_acnt' => null, 'provision_acnt' => '206029'],
    ]);

    expect($cost->refresh()->spc_expense_main_acnt)->toBe('404010')
        ->and($cost->spc_provision_acnt)->toBe('206029')
        ->and($submitted->refresh()->spv_submitted_by)->toBe($by)
        ->and($submitted->spv_status)->toBe(ShipStatusEnum::SUBMITTED);
});
```

Plus these, one `it` each:
- refused when the status is Draft, Amended or Confirmed (`'can change accounts only while it is submitted'`);
- refused without `-confirm` (`shipWorkflowUser(only: ['submit'])` → `'You are not allowed to change accounts'`);
- an unknown account (`'999999'`) throws `'These accounts do not exist in the ERP: 999999.'` and leaves the line unchanged;
- a blank `expense_main_acnt` or `provision_acnt` throws, and the line is unchanged;
- a `spc_sys_id` belonging to another provision is ignored (that line is unchanged, no exception);
- unchanged values write nothing: `ActivityLog` count for the provision is the same before and after (use `Modules\Core\Models\MgtHris\Master\Logs\ActivityLog`, never Spatie's `Activity`);
- a change writes one `Shipment Control` activity entry on the provision whose properties hold `changes` → `[spc_sys_id => ['expense_main_acnt' => ['from' => '404004', 'to' => '404010'], ...]]`.

- [ ] **Step 2: Run** → FAIL (method missing).
- [ ] **Step 3: Implement.** Order: check the status (`SUBMITTED`), then the permission (`$provision->workflowPermission('confirm')`), then reload with `findWithChildren`. Next, keep only the ids that belong to this provision's costs, trim each value and uppercase the mains (an empty string becomes null), require expense main and provision, and drop the fields that haven't changed. If nothing is left, return. Check the changed lines against the ERP with `assertAccountsUsable($this->accounts, ...)`, using `[main, sub, currency]` with the same currency fallback as `assertAccountsExist()` and the provision account with a null sub. Then save each changed cost model through `$this->provisions->transaction(...)` and write one activity entry. Lift the currency fallback (`strtoupper($cost->spc_currency ?: $invoice->spi_currency ?: $provision->spv_currency)`) into a private `lineCurrency()` that both callers use. Don't write `spv_modified_*` on the header.
- [ ] **Step 4: Run** `tests/Feature/Finance/Shipment/ShipProvisionWorkflowTest.php` → PASS.
- [ ] **Step 5: Commit** `feat(finance): let Finance change provision line accounts before confirming`

### Task 4: "Change Accounts" modal on the detail page

**Files:**
- Modify: `Modules/Finance/app/Livewire/Transaction/Shipment/ShipProvisionDetail.php`
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/partials/_detail-actions.blade.php` (button next to Confirm)
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/partials/_detail-modals.blade.php` (new modal, same pattern as `showPostModal`)
- Test: `tests/Feature/Finance/Shipment/ShipProvisionPagesTest.php`

**Interfaces:**
- Consumes: `changeAccounts()` and `canChangeAccounts()` from Task 3.
- Produces on the component:
  - `public bool $showAccountsModal = false;`
  - `public array $accountLines = [];`, keyed by `spc_sys_id`, holding the three account keys.
  - `#[Computed] canChangeAccounts(): bool`, `openAccountsModal(): void`, `saveAccounts(): void`.

- [ ] **Step 1: Write the failing test:**

```php
it('lets Finance change accounts on a submitted provision from the page', function () {
    $provision = /* exportProvision fixture as in 'runs the workflow from the page' */;
    $page = Livewire::actingAs($this->user)
        ->test(ShipProvisionDetail::class, [...])
        ->call('submit')
        ->assertSee('Change Accounts')
        ->call('openAccountsModal')
        ->assertSet('showAccountsModal', true);

    $costId = $provision->invoices->first()->costs->first()->spc_sys_id;
    $page->set("accountLines.{$costId}.expense_main_acnt", '404010')
        ->call('saveAccounts')
        ->assertSet('showAccountsModal', false)
        ->assertDispatched('butter-success');

    expect($provision->invoices->first()->costs->first()->refresh()->spc_expense_main_acnt)->toBe('404010');
});
```

Also: a Draft provision → `assertDontSee('Change Accounts')`; `saveAccounts` with `'999999'` → `assertDispatched('butter-error')` and the modal stays open.

- [ ] **Step 2: Run** → FAIL.
- [ ] **Step 3: Implement.**
  - `openAccountsModal()` fills `$accountLines` from `provision()->invoices.costs`.
  - `saveAccounts()` runs `$this->validate(['accountLines.*.expense_main_acnt' => 'required|string|max:20', 'accountLines.*.expense_sub_acnt' => 'nullable|string|max:20', 'accountLines.*.provision_acnt' => 'required|string|max:20'])`, then goes through the existing `run()` helper and closes the modal inside the callback (like `post()`).
  - Add `canChangeAccounts` to the `unset` list in `run()`.
  - Modal: use `<x-ui::modal max-width="4xl">` with a `<x-ui::table>` that has one row per cost: invoice no, activity code and amount as plain text, then three `<x-ui::form.input class="font-mono">`, each with `@error` under it. Use `wire:key="acct-{{ $cost->spc_sys_id }}"` on rows. Cancel and Save buttons follow the post modal, with `wire:loading` on Save.
  - The button sits in `_detail-actions` under `@if ($this->canChangeAccounts)`, with a Font Awesome **5** icon (`fas fa-exchange-alt`).
- [ ] **Step 4: Run** `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment` → all PASS, then `vendor/bin/pint --parallel --dirty`.
- [ ] **Step 5: Check it in the browser** on a Submitted import provision: the button shows, the modal lists the lines, saving updates the account column in the invoices table and the audit trail still names the Exim submitter. Dark mode looks right.
- [ ] **Step 6: Commit** `feat(finance): add a change-accounts modal to the provision detail page`
