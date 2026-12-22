# Provision: Pull from EDN Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A "Pull from EDN" button on a new export provision that opens the delivery-note picker and fills the export header from the EDN you attach, plus the ESC/STA/SI columns in the export picker.

**Architecture:** The shared doc picker (`_shipment-pickers.blade.php`) gets the new export columns, so the provision and bill screens both get them. `ShipProvisionInput` gets a `$docPickerFillsHeader` flag: `openEdnPullPicker()` turns it on, and `attachDoc()` reads it to fill the header. The Documents "Attach" button never turns it on, so its behaviour does not change.

**Tech Stack:** Laravel 12, Livewire 3, Pest 4 (SQLite), UI module Blade components.

**Spec:** `.docs-me/superpowers/exim-shipment-control/2026-12-18-provision-pull-from-edn-design.md`

## Global Constraints

- Export only. The import PO picker's columns and behaviour stay exactly as they are.
- Export picker columns, in this order: Document, ESC, STA, SI No., Destination, Customer. No value column on export.
- Customer cell: fixed width, one line, cut with an ellipsis, full name in a `title` attribute.
- Header fill map, EDN row key → form key: `si_no`→`si_no`, `peb_type`→`peb_type`, `destination`→`destination`, `inco_term`→`inco_term`.
- EIN: `ShipSalesDocRepositoryInterface::exportInvoiceNumbersFor([$docNo])[$docNo]`, joined with `', '` (the separator the bill uses). If none is found, leave `form.ein_no` alone and say nothing.
- No customer → error on `form.customer_code`: `Choose the customer first.` The picker stays closed.
- Success toast: `butter-success`, `Filled from {doc_no}.`
- Tests: `php artisan test --parallel --processes=4 <path>`. Formatting: `vendor/bin/pint --parallel --dirty`.
- Read `.github/COMMIT_CONVENTION.md` before the first commit. Never push.

## Review Focus

1. **Pull mode leaking into a normal attach.** Open Pull from EDN, close the picker, then attach from Documents: the header must not change. (Task 2, test `does not fill the header after the pull picker was closed`)
2. **An EDN with a blank field.** The ERP often has no SI No. or PEB yet. A blank EDN value leaves the header value alone instead of wiping what was typed. This refines "overwrite" in the spec; raise it with the user at handoff. (Task 2, test `keeps a header value the EDN has no value for`)
3. **Pulling an EDN that is already attached.** The header fills, there's no "already attached" error, and the document is not added twice. (Task 2, test `fills the header from an EDN that is already attached without adding it twice`)
4. **Calling the action when the button is hidden** (edit mode, import, SI linked). The server refuses, not just the view. (Task 2, test `refuses to pull from an EDN on an import, an SI-linked or a saved provision`)
5. **More than one EIN for one EDN.** Joined `EIN-1, EIN-2`. (Task 2, test `joins every EIN the EDN has`)

---

### Task 1: Export picker columns

**Files:**
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/partials/_shipment-pickers.blade.php` (the doc-picker `<x-ui::modal wire:model="showDocPicker">` block)
- Test: `tests/Feature/Finance/Shipment/ShipProvisionPullFromEdnTest.php` (create)

**Interfaces:**
- Consumes: delivery-note rows as `deliveryNoteRow()` returns them (`doc_no`, `esc_no`, `sta_no`, `si_no`, `destination`, `customer_name`, `value`).
- Produces: nothing for Task 2 beyond the test file and its `beforeEach`.

- [ ] **Step 1: Write the failing tests**

New file. `beforeEach`: `ShipmentFixture::masters()`, then `ShipErpFakes::bind(deliveryNotes: [...])` with one row:
`['doc_no' => 'EDN-2026000495', 'esc_no' => 'ESC-2026000101', 'sta_no' => 'STA-2026000202', 'si_no' => 'SI-0091', 'destination' => 'ROTTERDAM', 'peb_type' => 'PEB-BIASA', 'inco_term' => 'FOB', 'customer_code' => 'CUST001', 'customer_name' => 'A Very Long Customer Name Trading Company Limited', 'value' => 123456.78, 'eins' => ['EIN-2026000777']]`,
and `$this->user = shipProvisionUser()`.

```php
it('lists ESC, STA, SI and destination in the export EDN picker, and no value', function () {
    Livewire::withQueryParams(['direction' => 'EXPORT'])->actingAs($this->user)
        ->test(ShipProvisionInput::class)
        ->call('openDocPicker')
        ->assertSeeInOrder(['ESC-2026000101', 'STA-2026000202', 'SI-0091', 'ROTTERDAM'])
        ->assertSeeHtml('title="A Very Long Customer Name Trading Company Limited"')
        ->assertDontSee('123,456.78');
});

it('keeps the value and account columns in the import PO picker', function () {
    // ShipErpFakes::bind(purchaseOrders: [...one PO with remaining_value 5000, main_acnt '404004'...]),
    // direction IMPORT, form.supplier_code set to that PO's supplier
    // ->call('openDocPicker')->assertSee('Remaining')->assertSee('5,000.00')->assertSee('404004')
});
```

Fill in the PO row from the shape `ShipErpFakes` already uses for `$purchaseOrders`.

- [ ] **Step 2: Run them and check they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipProvisionPullFromEdnTest.php`
Expected: the export test FAILS (no ESC/STA in the output; the value is shown). The import test PASSES.

- [ ] **Step 3: Change the doc picker's columns**

For `! $isImport`: header and body cells Document, ESC, STA, SI No., Destination, Customer, then the action cell. Print `-` for a blank cell. Customer `td` gets something like `w-48 max-w-48 truncate` plus `title="{{ $row['customer_name'] ?? '' }}"`. Leave the import branch as it is: Document, Supplier, Capex No., Account, Remaining. The empty-state `colspan` becomes `{{ $isImport ? 6 : 7 }}`. Widen the modal only if the six columns don't fit at `5xl`.

- [ ] **Step 4: Run them and check they pass**

Same command. Expected: both PASS.

- [ ] **Step 5: Format and commit**

```bash
vendor/bin/pint --parallel --dirty
git add Modules/Finance/resources/views/livewire/transaction/shipment/partials/_shipment-pickers.blade.php tests/Feature/Finance/Shipment/ShipProvisionPullFromEdnTest.php
git commit -m "feat(finance): show ESC, STA, SI and destination in the export EDN picker"
```

---

### Task 2: Pull from EDN fills the export header

**Files:**
- Modify: `Modules/Finance/app/Livewire/Transaction/Shipment/ShipProvisionInput.php` (picker properties near line 142; `openDocPicker()` and `attachDoc()` near lines 1030-1110)
- Modify: `Modules/Finance/resources/views/livewire/transaction/shipment/partials/_provision-header.blade.php` (header actions, next to `btn-pull-si`)
- Test: `tests/Feature/Finance/Shipment/ShipProvisionPullFromEdnTest.php`

**Interfaces:**
- Consumes: Task 1's test file and `beforeEach`. Also the existing `attachDoc(array $row): void`, `isEditable()`, `isImport()`, and `ShipSalesDocRepositoryInterface::exportInvoiceNumbersFor(array $ednNos): array<string, list<string>>`.
- Produces:
  - `public bool $docPickerFillsHeader = false;`
  - `public function openEdnPullPicker(): void`
  - `public function updatedShowDocPicker(bool $value): void` (when the value is `false`, the flag goes back to `false`)
  - `private function fillHeaderFromEdn(array $row): void`

- [ ] **Step 1: Write the failing tests**

All tests use `Livewire::withQueryParams(['direction' => 'EXPORT'])->actingAs($this->user)->test(ShipProvisionInput::class)`. `$edn` is the `beforeEach` row as an array.

```php
it('fills the export header from the EDN pulled', function () {
    // ->set('form.customer_code', 'CUST001')->call('openEdnPullPicker')->assertSet('showDocPicker', true)
    // ->call('attachDoc', $edn)
    // assertSet: form.si_no 'SI-0091', form.peb_type 'PEB-BIASA', form.destination 'ROTTERDAM',
    //            form.inco_term 'FOB', form.ein_no 'EIN-2026000777', showDocPicker false, docPickerFillsHeader false
    // docs has one row with doc_no 'EDN-2026000495'; ->assertDispatched('butter-success')
});

it('asks for the customer before opening the EDN picker', function () {
    // no customer_code; ->call('openEdnPullPicker')
    // ->assertHasErrors('form.customer_code')->assertSet('showDocPicker', false)->assertSet('docPickerFillsHeader', false)
});

it('leaves the header alone when the EDN is attached from Documents', function () {
    // customer set, form.si_no 'TYPED'; ->call('openDocPicker')->call('attachDoc', $edn)
    // ->assertSet('form.si_no', 'TYPED'); form.destination stays null
});

it('does not fill the header after the pull picker was closed', function () {
    // customer set; ->call('openEdnPullPicker')->set('showDocPicker', false)->assertSet('docPickerFillsHeader', false)
    // then ->call('openDocPicker')->call('attachDoc', $edn)->assertSet('form.si_no', null)
});

it('keeps a header value the EDN has no value for', function () {
    // customer set, form.si_no 'TYPED'; pull an EDN row with 'si_no' => null
    // ->assertSet('form.si_no', 'TYPED')->assertSet('form.destination', 'ROTTERDAM')
});

it('leaves the EIN alone when the EDN has none yet', function () {
    // rebind with 'eins' => []; form.ein_no 'EIN-OLD'; pull → assertSet('form.ein_no', 'EIN-OLD')
});

it('joins every EIN the EDN has', function () {
    // rebind with 'eins' => ['EIN-1', 'EIN-2']; pull → assertSet('form.ein_no', 'EIN-1, EIN-2')
});

it('fills the header from an EDN that is already attached without adding it twice', function () {
    // customer set; ->call('openDocPicker')->call('attachDoc', $edn)  (header untouched)
    // ->call('openEdnPullPicker')->call('attachDoc', $edn)
    // ->assertSet('form.si_no', 'SI-0091'); count(docs) === 1; ->assertNotDispatched('butter-error')
});

it('refuses to pull from an EDN on an import, an SI-linked or a saved provision', function () {
    // three cases, each ->call('openEdnPullPicker')->assertSet('showDocPicker', false):
    //  (a) withQueryParams direction IMPORT
    //  (b) EXPORT with form.ses_sys_id set to 1
    //  (c) an existing export provision opened by trans no (ShipmentFixture's existing provision factory)
});

it('shows Pull from EDN only on a new export provision with no SI', function () {
    // new EXPORT → assertSee('Pull from EDN'); ->set('form.ses_sys_id', 1) → assertDontSee('Pull from EDN');
    // new IMPORT → assertDontSee('Pull from EDN')
});
```

- [ ] **Step 2: Run them and check they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipProvisionPullFromEdnTest.php`
Expected: the new tests FAIL with "Unable to call component method [openEdnPullPicker]" (or similar). Task 1's tests and `leaves the header alone when the EDN is attached from Documents` PASS.

- [ ] **Step 3: Implement**

- `openEdnPullPicker()`: return without doing anything unless `isEditable()`, `! isImport()`, `blank($this->transNo)`, and `blank($this->form['ses_sys_id'] ?? null)`. With no customer, `addError('form.customer_code', 'Choose the customer first.')` and return. Otherwise call `openDocPicker()`, **then** set the flag to `true` (the order matters, because `openDocPicker()` resets it).
- `openDocPicker()`: add `$this->docPickerFillsHeader = false;`.
- `updatedShowDocPicker(bool $value)`: when the value is `false`, set the flag to `false`. This covers the modal's Close button and the backdrop.
- `attachDoc()`: read the flag into a local first. In the "already attached" loop, when the flag is on, skip the error and the push. Then, for both new and already-attached rows, call `fillHeaderFromEdn($row)` when the flag was on. Finish by setting `showDocPicker` to `false` and the flag to `false` (the early `return` currently skips the close, so restructure it so the pull path always closes).
- `fillHeaderFromEdn(array $row)`: for each pair in the fill map, assign only when `filled($row[$key])`. For EIN: `$eins = app(ShipSalesDocRepositoryInterface::class)->exportInvoiceNumbersFor([$docNo])[$docNo] ?? []`; when the list isn't empty, set `form.ein_no` to `implode(', ', array_unique($eins))`. Dispatch the success toast.
- View: in the `@if ($editable && $transNo === null)` block, inside the existing `@if (! $isImport && blank($form['ses_sys_id'] ?? null))`, add after "Pull from SI": `<x-ui::button.index type="button" size="sm" variant="secondary" icon="fas fa-truck" wire:click="openEdnPullPicker" wire:key="btn-pull-edn">Pull from EDN</x-ui::button.index>`. Use a Font Awesome **5** icon name.

- [ ] **Step 4: Run them and check they pass**

Same command. Expected: all PASS. Then run the neighbouring files to catch any change in `attachDoc()` behaviour:
`php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipProvisionInputTest.php tests/Feature/Finance/Shipment/ShipBillInputTest.php tests/Feature/Finance/Shipment/ShipProvisionPullFromBlTest.php`
Expected: all PASS.

- [ ] **Step 5: Format and commit**

```bash
vendor/bin/pint --parallel --dirty
git add Modules/Finance/app/Livewire/Transaction/Shipment/ShipProvisionInput.php Modules/Finance/resources/views/livewire/transaction/shipment/partials/_provision-header.blade.php tests/Feature/Finance/Shipment/ShipProvisionPullFromEdnTest.php
git commit -m "feat(finance): pull the export provision header from an EDN"
```
