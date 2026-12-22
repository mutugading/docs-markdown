# Import Shipment Budget: provision and payment columns per BL — design

Date: 2026-12-22 · Size: small change · Status: awaiting approval

## Why

Finance and Exim cannot easily tell which import BLs already have a provision and which are already paid.
The import budget shows only the estimate (Duty, Freight, THC, Est. Budget), so they look each BL up by hand.

## What changes

Six columns are added after **Est. Budget**, one row per BL as today:

| Column | Source |
|---|---|
| Duty Provision | `spv_trans_no` of the BL's **PIB** provision(s) |
| Duty Amount | the provision's IDR base total |
| Duty Payment Voucher | `spv_pay_voucher` of that provision (BPS, written at provision post) |
| Freight Provision | `spv_trans_no` of the BL's **SHIP** provision(s) |
| Freight Amount | the provision's IDR base total |
| Freight Payment Voucher | `spv_pay_voucher` of that provision (ADVP advance, written at provision post) |

A blank payment voucher means "not paid yet". A blank provision means "no provision yet".

Where:

1. **Finance → Shipment reports → BL Budget** (`BlBudgetReportPage` preview and the queued Excel export
   `BlBudgetReport` / `BlBudgetExport`).
2. **Report module → Report Definition #283 "Import Shipment Budget"** (raw Oracle SQL, ETA date range).

## Rules

- A provision belongs to a BL through `spv_sif_sys_id` only, direction `IMPORT`. Provisions that only carry
  the same BL number (legacy, never linked) are not counted. On dev, 7 of 27 BLs have such provisions and
  will show blanks; accepted.
- Cost type `PIB` → Duty, `SHIP` → Freight. The SHIP provision also holds THC and fees, so Freight Amount is
  the whole shipping-line provision and won't equal the Freight or THC estimate. Accepted, label stays
  "Freight".
- Every status counts, drafts included (a provision that is deleted no longer exists).
- More than one provision of a type on one BL: numbers and vouchers comma-separated (in trans no. order),
  amounts added together. Not seen on linked BLs yet; legacy data has 33 such cases.
- Amount = the provision's IDR base total, the same figure as `ShipProvision::spv_total_base`
  (sum of each invoice's rounded sum of `spc_base_amount`). It is in IDR like the budget columns.
- TOTAL row: the two amount columns are summed; number and voucher columns blank.

## Out of scope

- EMKL (not part of the import budget) and its settlement payment.
- Payment requests (never used).
- The Import BL list page (`ShipImportFileList`): left for now.

## Approaches considered

1. **Eager-load the provisions and summarise in PHP.** Chosen for the Finance BL Budget page and its export:
   both already load BLs through Eloquent, it runs on SQLite in CI, and it costs a couple of extra queries.
2. **Aggregate in SQL** (`LISTAGG`). Chosen for Report Definition #283, which is Oracle-only SQL already
   (it uses `LISTAGG` for containers and `ROLLUP` for the TOTAL). Rejected for the Finance page because
   SQLite has no `LISTAGG`.
3. **Store the summary on `ship_import_file`.** Rejected: a second copy to keep in sync with every provision
   save/post, plus a migration and backfill.

## How (decided)

- **Finance page:** `ShipReportService::blBudget()` eager-loads the BL's import PIB/SHIP provisions with their
  invoices' derived totals (`withDerivedTotals()`), and adds the six values to each row array. The preview
  table and `BlBudgetExport` (headings, `map()`, TOTAL row) show them. Provision and voucher columns are
  written as text (`identifierColumns()`), since trans numbers look numeric.
- **Definition #283:** new SQL that adds a per-BL, per-cost-type subquery (`LISTAGG` of trans no. and pay
  voucher, sum of base amount) joined into `priced`, carried through the `ROLLUP` composite set. Definitions
  are data, not code: the new SQL goes in the plan, and the user pastes it into the Report Definition form
  (or moves it with the report transfer export/import). No migration.

## Left to the builder

- The helper's name and whether it lives in the service or a small support class.
- Exact SQL shape for #283, as long as it matches the rules above and the existing TOTAL row still works.
- Tests: extend `tests/Feature/Finance/Shipment/ShipBlBudgetReportTest.php` (linked PIB + SHIP, two of one
  type, draft, unlinked legacy provision ignored, EMKL ignored, TOTAL sums). Verify the #283 SQL against
  the dev Oracle database.
- Update `Modules/Finance/docs/shipment-control.md` §11 (BL Budget columns).
