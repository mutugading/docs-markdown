# TEMPORARY: interest voucher P / X−P from Finance's manual provision

Marker in code: `TEMPORARY(lc-manual-provision)`. Find every edit with:

```bash
grep -rn "TEMPORARY(lc-manual-provision)" Modules tests
```

## Why

Finance books the month-end interest provisions by hand in the ERP. They don't post them through
the Interest Provision page, so our `lc_interest_provision` rows are incomplete. The interest payment
saves P = `accumulatedForShipment()`, which is the sum of our POSTED rows, so the payment voucher
splits X into the wrong Interest Payable and Interest Expense amounts.

Finance's example is shipment **MI77126000255001**: USD 29,200 at 6.04%, financing date 2026-06-04,
interest paid on 2026-12-01.

| | Finance | Before this fix |
|---|---|---|
| X (interest to pay date) | 881.84 | 881.84 |
| P → DR 208060 Interest Payable | **876.93** | 279.25 (only Jun + Jul were posted here) |
| X − P → DR 407003 Interest Expense | **4.91** (1 day) | 602.59 |

## What the temporary rule does

Only the **payment voucher** changes (approach 2). `PaymentTemplateService::interestPaymentLines()`
no longer reads P from `lcp_provision_amount`. It calls `financeManualProvision()` instead:

- P covers the accrual start (`LcPaymentService::accrualStartFor()`) up to the end of the month
  **before** the pay month, capped at maturity.
- Each month counts from the day after its start to its last day inclusive. The first month counts
  from the day after the financing date, so June = 26 days.
- Each month is rounded on its own, then the months are added up. This is why P is 876.93 and not
  876.94.
- X − P is whatever is left over.
- If the shipment, start date, principal or rate is missing, it falls back to the stored
  `lcp_provision_amount`.

## What it does NOT change (known gaps while it is in place)

- The payment panel (`LcPaymentInputPage`) still shows the **old** P and X − P ("Accumulated
  Provision (P)"). Finance should go by the voucher, not the panel.
- `lcp_provision_amount` / `lcp_difference` on `lc_payment` still store the old figures.
- Reversing our own provision rows when a payment is saved works as before.
- X, the early days and the saving are unchanged.
- It also applies to vouchers rebuilt for payments recorded before this fix.

## Edits to undo

1. `Modules/LcControl/app/Services/Erp/PaymentTemplateService.php`
   - In `interestPaymentLines()`, put `$provision` back to
     `round((float) ($payment->lcp_provision_amount ?? 0), 2); // P` and drop the marker comment.
   - Delete the `financeManualProvision()` method.
2. `tests/Feature/LcControl/InterestVoucherNarrativeTest.php`
   - In "leaves an unsplit interest payment…", drop the `'2026-07-31'` argument and its comment.
     The `$payDate` parameter on `lc178InterestVoucher()` can stay or go.
3. Delete `tests/Feature/LcControl/FinanceManualProvisionTest.php`.
4. Delete this file.

Then run `php artisan test --parallel --processes=4 tests/Feature/LcControl`.

## Before reverting

Revert only once Finance's provisions are in `lc_interest_provision`, posted through the Interest
Provision page or imported, so `accumulatedForShipment()` gives the same P they book. Also settle the
day-count question that came up: their manual count starts the day **after** the financing date,
while the module counts the financing day itself (June 27 vs 26 days). If Finance keeps their rule,
the permanent fix changes how `LcInterestProvisionService::calculateForShipment()` counts days, and
it isn't just a revert.
