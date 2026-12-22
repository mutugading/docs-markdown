# BL Budget provision and payment columns — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show, per import BL on the Import Shipment Budget, its Duty (PIB) and Freight (SHIP) provision number,
IDR amount and payment voucher, so Finance and Exim can see what is provisioned and paid.

**Architecture:** The Finance BL Budget page and its Excel export read rows from
`ShipReportService::blBudget()`; that method eager-loads the BL's import PIB/SHIP provisions and adds six keys
to each row. Report Definition #283 is Oracle SQL stored as data; its new text is already written and verified
in `2026-12-22-rd283-import-shipment-budget.sql` (same folder) and is applied by a person, not by code.

**Tech Stack:** Laravel 12, Livewire 3, Maatwebsite Excel, Pest 4 (SQLite in CI), Oracle (dev `192.168.0.7`).

**Spec:** `.docs-me/superpowers/exim-shipment-control/2026-12-22-bl-budget-provision-columns-design.md`

## Global Constraints

- Columns, in this order, after `Est. Budget`: `Duty Provision`, `Duty Amount`, `Duty Payment Voucher`,
  `Freight Provision`, `Freight Amount`, `Freight Payment Voucher`.
- Duty = cost type `PIB`, Freight = cost type `SHIP`. EMKL and payment requests are never read.
- A provision counts only when `spv_sif_sys_id` = the BL's `sif_sys_id` **and** `spv_direction` = `IMPORT`.
  Matching on `spv_bl_no` alone is forbidden. Every status counts, drafts included.
- Several provisions of one type: trans numbers and vouchers joined with `', '` in `spv_trans_no` order, nulls
  skipped; amounts added together.
- Amount = `ShipProvision::spv_total_base` (IDR base). No provision of that type → amount `null`, not `0`.
- TOTAL row: the two amount columns are summed; provision and voucher cells blank.
- Excel: provision and voucher columns are written as text (`WritesIdentifiersAsText`).
- Tests: `php artisan test --parallel --processes=4 <path>`. Format: `vendor/bin/pint --parallel --dirty`.
- Commits: read `.github/COMMIT_CONVENTION.md` first; scope `finance`. Never push.

## Review Focus

1. A provision with an invoice but no cost lines (a fresh draft) → its number shows, amount `0.0` (matches the
   SQL's `NVL(..., 0)`). Pinned in Task 1.
2. Two provisions of one type where only one is posted → voucher cell is just the posted voucher, no stray
   `", "`. Pinned in Task 1.
3. A legacy provision carrying the BL's number but no `spv_sif_sys_id` → ignored. Pinned in Task 1.
4. An all-digit trans number (`2026001209`) in Excel → stays text, not a number. Pinned in Task 2.
5. A period where no BL has a provision → TOTAL amount cells are `0`, every other row blank. Pinned in Task 2.

---

### Task 1: Provision columns on the BL Budget rows

**Files:**
- Modify: `Modules/Finance/app/Services/Reports/Shipment/ShipReportService.php` (`blBudget()`, ~line 271)
- Test: `tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php`

**Interfaces:**
- Produces: each row of `ShipReportService::blBudget(array $filters): Collection` gains
  `duty_provision: ?string`, `duty_provision_amount: ?float`, `duty_pay_voucher: ?string`,
  `freight_provision: ?string`, `freight_provision_amount: ?float`, `freight_pay_voucher: ?string`.

- [ ] **Step 1: Write the failing tests**

Add a file-local helper and three tests. Build provisions with the existing factories:
`ShipProvision::factory()->pib()` for PIB, `ShipProvision::factory()->import()->state(['spv_cost_type' => 'SHIP'])`
for SHIP, then `ShipProvisionInvoice::factory()->forProvision($p)` and
`ShipProvisionCost::factory()->forInvoice($inv)->line($code, 1, $amount)`.

```php
/** @param array<int, float> $lines one cost line per amount; [] = an invoice with no lines */
function budgetProvision(ShipImportFile $bl, string $costType, string $transNo, array $lines, ?string $payVoucher = null, array $attributes = []): ShipProvision

it('adds each BL\'s duty and freight provision, amount and payment voucher', function () {
    $bl = budgetBl(['sif_bl_no' => 'BL-P', 'sif_transport_mode' => 'SEA_LCL']);
    budgetProvision($bl, 'PIB', '2026001209', [2_000_000, 500_000], 'BPS-2026120074');
    budgetProvision($bl, 'SHIP', '2026001208', [3_211_500], 'ADVP-2026120016');
    budgetProvision($bl, 'EMKL', '2026001221', [9_999_999], 'X');                      // ignored
    budgetProvision($bl, 'PIB', '2026009999', [7], 'BPS-OLD', ['spv_sif_sys_id' => null, 'spv_bl_no' => 'BL-P']); // legacy, ignored
    $bare = budgetBl(['sif_bl_no' => 'BL-NONE', 'sif_transport_mode' => 'SEA_LCL']);

    $rows = app(ShipReportService::class)->blBudget(['from' => '2026-12-01', 'to' => '2026-12-07'])->keyBy('bl_no');

    expect($rows['BL-P'])->toMatchArray([
        'duty_provision' => '2026001209', 'duty_pay_voucher' => 'BPS-2026120074',
        'freight_provision' => '2026001208', 'freight_pay_voucher' => 'ADVP-2026120016',
    ])
        ->and($rows['BL-P']['duty_provision_amount'])->toEqualWithDelta(2_500_000, 0.01)
        ->and($rows['BL-P']['freight_provision_amount'])->toEqualWithDelta(3_211_500, 0.01)
        ->and($rows['BL-NONE'])->toMatchArray([
            'duty_provision' => null, 'duty_provision_amount' => null, 'duty_pay_voucher' => null,
            'freight_provision' => null, 'freight_provision_amount' => null, 'freight_pay_voucher' => null,
        ]);
});

it('joins two provisions of one type and skips the one not yet paid', function () {
    $bl = budgetBl(['sif_bl_no' => 'BL-2', 'sif_transport_mode' => 'SEA_LCL']);
    budgetProvision($bl, 'SHIP', '2026001226', [1_000_000]);                 // draft, unpaid
    budgetProvision($bl, 'SHIP', '2026001225', [2_000_000], 'ADVP-1');

    $row = app(ShipReportService::class)->blBudget(['from' => '2026-12-01', 'to' => '2026-12-07'])->first();

    expect($row['freight_provision'])->toBe('2026001225, 2026001226')
        ->and($row['freight_pay_voucher'])->toBe('ADVP-1')
        ->and($row['freight_provision_amount'])->toEqualWithDelta(3_000_000, 0.01);
});

it('shows a provision with no cost lines yet at zero', function () {
    $bl = budgetBl(['sif_bl_no' => 'BL-0', 'sif_transport_mode' => 'SEA_LCL']);
    budgetProvision($bl, 'PIB', '2026001300', []);

    $row = app(ShipReportService::class)->blBudget(['from' => '2026-12-01', 'to' => '2026-12-07'])->first();

    expect($row['duty_provision'])->toBe('2026001300')->and($row['duty_provision_amount'])->toBe(0.0);
});
```

- [ ] **Step 2: Run the tests and see them fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php`
Expected: the three new tests FAIL on missing key `duty_provision`; the two existing tests pass.

- [ ] **Step 3: Implement**

In `blBudget()`, replace `->with('containers')` with an eager load of `containers` plus `provisions`
constrained to `spv_direction = ShipDirectionEnum::IMPORT`, `spv_cost_type IN ('PIB','SHIP')`, ordered by
`spv_trans_no`, with `withDerivedTotals()` (so `spv_total_base` costs no query per provision). Add a private
`provisionColumns(ShipImportFile $file): array` returning the six keys; each row merges it in. For each cost
type: `null` for all three when there is no provision; otherwise `implode(', ', ...)` of trans numbers, the sum
of `spv_total_base` as float, and `implode(', ', ...)` of the non-blank `spv_pay_voucher` values (`null` when none).

- [ ] **Step 4: Run the tests and see them pass**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php`
Expected: all 5 PASS.

- [ ] **Step 5: Commit**

```bash
vendor/bin/pint --parallel --dirty
git add Modules/Finance/app/Services/Reports/Shipment/ShipReportService.php tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php
git commit -m "feat(finance): add duty and freight provision and payment voucher to the BL budget rows"
```

---

### Task 2: Show the columns on the page and in the Excel sheet

**Files:**
- Modify: `Modules/Finance/app/Exports/Reports/Shipment/BlBudgetExport.php`
- Modify: `Modules/Finance/resources/views/livewire/reports/shipment/bl-budget-report-page.blade.php` (table ~lines 46-85)
- Modify: `Modules/Finance/docs/shipment-control.md` §11 (add a BL Budget bullet)
- Test: `tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php`

**Interfaces:**
- Consumes: the six row keys from Task 1.

- [ ] **Step 1: Write the failing tests**

```php
it('writes the provision columns to the sheet, as text, with amounts in the total', function () {
    $bl = budgetBl(['sif_bl_no' => 'BL-X', 'sif_transport_mode' => 'SEA_LCL']);
    budgetProvision($bl, 'PIB', '2026001209', [2_500_000], 'BPS-2026120074');
    budgetProvision($bl, 'SHIP', '2026001208', [1_000_000]);
    $export = new BlBudgetExport(app(ShipReportService::class), ['from' => '2026-12-01', 'to' => '2026-12-07']);

    expect(array_slice($export->headings(), 9))->toBe(['Duty Provision', 'Duty Amount', 'Duty Payment Voucher',
        'Freight Provision', 'Freight Amount', 'Freight Payment Voucher'])
        ->and(array_slice($export->map($export->collection()->first()), 9))
        ->toBe(['2026001209', 2500000.0, 'BPS-2026120074', '2026001208', 1000000.0, null])
        ->and($export->identifierColumns())->toBe(['E', 'J', 'L', 'M', 'O']);

    $total = $export->collection()->last();
    expect($total['duty_provision'])->toBeNull()
        ->and($total['duty_provision_amount'])->toEqualWithDelta(2_500_000, 0.01)
        ->and($total['freight_provision_amount'])->toEqualWithDelta(1_000_000, 0.01);
});

it('totals zero provision amount when no BL is provisioned', function () {
    budgetBl(['sif_bl_no' => 'BL-N', 'sif_transport_mode' => 'SEA_LCL']);
    $total = (new BlBudgetExport(app(ShipReportService::class), ['from' => '2026-12-01', 'to' => '2026-12-07']))->collection()->last();

    expect($total['duty_provision_amount'])->toEqual(0)->and($total['freight_provision_amount'])->toEqual(0);
});
```

Extend the existing page test: after `->assertSee('Est. Budget Shipment')`, create a BL with a PIB provision
inside this week (the page's default period is `now()->startOfWeek()`..`endOfWeek()`) and
`->assertSee('Duty Payment Voucher')->assertSee('BPS-2026120074')`.

- [ ] **Step 2: Run the tests and see them fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php`
Expected: the new export tests FAIL on headings length; the page assertion FAILS on `Duty Payment Voucher`.

- [ ] **Step 3: Implement**

- `BlBudgetExport`: append the six headings; TOTAL row gets the six keys (`null` for provision/voucher,
  `$rows->sum(...)` for the two amounts); `map()` appends the six values (amounts through `$money`);
  `identifierColumns()` returns `['E', 'J', 'L', 'M', 'O']`; update the class docblock.
- Blade: six `<x-ui::table.th>` after Est. Budget (amounts `text-right`); six cells per row (amounts through
  `$money`, text cells `{{ $row[...] ?? '—' }}`); TOTAL row gets blank cells for the text columns and
  `$money($rows->sum(...))` for the amounts.
- Docs §11: one bullet: BL Budget adds Duty/Freight provision, IDR amount and payment voucher from the BL's
  attached import PIB/SHIP provisions; EMKL is not part of it; Report Definition #283 carries the same columns.

- [ ] **Step 4: Run the tests and see them pass**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php`
Expected: all PASS. Then the whole shipment folder for regressions:
`php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment` — Expected: PASS.

- [ ] **Step 5: Commit**

```bash
vendor/bin/pint --parallel --dirty
git add Modules/Finance/app/Exports/Reports/Shipment/BlBudgetExport.php Modules/Finance/resources/views/livewire/reports/shipment/bl-budget-report-page.blade.php Modules/Finance/docs/shipment-control.md tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php
git commit -m "feat(finance): show provision and payment voucher columns on the BL budget page and sheet"
```

---

### Task 3: Report Definition #283 (applied by a person, no code)

**Files:**
- Use: `.docs-me/superpowers/exim-shipment-control/2026-12-22-rd283-import-shipment-budget.sql`

Already done while planning, on dev Oracle (`192.168.0.7`): the SQL passes `SqlGuard::assertSafe()`, returns
one row per BL plus TOTAL for ETA 2026-11-01..2027-01-31, and its amounts equal `spv_total_base`
(2026001209 = 60,386,700; 2026001222 = 48,918,748; 2026001240 = 885,897,441).

- [ ] **Step 1:** In each environment, open Report → Admin → Report Definitions → "Import Shipment Budget"
  (dev id 283; the id can differ elsewhere, find it by name), replace the query with the file's contents, save.
  Or carry it across with the report transfer export/import.
- [ ] **Step 2:** Run the report for this week's ETA range and check the six new columns and the TOTAL row.

No commit: definitions are data.
