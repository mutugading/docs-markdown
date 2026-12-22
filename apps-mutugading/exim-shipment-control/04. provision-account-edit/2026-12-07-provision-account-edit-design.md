# Provision: Finance changes line accounts before confirming — design

Date: 2026-12-07 · Size: small change · Approach: A (picked by Mike)

## Why

Exim submits a provision with the accounts the master tariff filled in. Finance sometimes wants
different accounts. Today Finance has to revoke, edit and submit the provision themselves, which
overwrites `spv_submitted_by` (the Exim person's name). Finance should not be able to submit or
revoke provisions at all.

## Goals

- Finance can change each line's accounts on a **Submitted** provision, from the detail page.
- Finance can no longer submit or revoke provisions.
- A provision can be confirmed only when it is Submitted, so Exim always submits it first.
- "Submitted by" keeps the Exim user.

## Non-goals / anti-goals

- No account changes after Confirm. Amend stays the way to do that, as it is today. The voucher
  and any bills already carry the old accounts.
- Finance does not change anything other than accounts in the modal: amounts, vendor, tariff and
  so on stay as they are.
- No change to bills (settlements). Bills share `ShipWorkflowActionEnum`, so the enum stays as it is.

## Approaches

- **A. Reuse `-provision-confirm` as the gate for changing accounts (picked).** Needs no new
  permission. Whoever may confirm may fix the accounts just before confirming.
- B. A separate `-provision-account-edit` permission. Turned down: it adds an extra grant to
  manage and nothing needs it yet.
- C. An "accounts only" mode on `ShipProvisionInput`. Turned down: that page is large and built
  for Draft/Amended, so locking it down is more work and more risk than a small modal.

## Design

1. **Permission migration** (Finance module, idempotent, with `down()`, following the shape of
   `2026_11_12_130000_restrict_min_price_print_to_signer.php`): revoke
   `finance-shipment-provision-submit` from the `Finance` role. Because revoke reuses `-submit`,
   Finance loses revoke as well. Also take it out of the `Finance` grant in
   `ShipmentRolesAndPermissionsSeeder` so a fresh seed matches. Do this by splitting the
   provision `-submit` out of what Finance receives, not by dropping it from `allPermissions()`;
   Super Admin and the Exim roles keep it.
2. **Confirm only from Submitted**: `ShipProvisionWorkflowService::confirm()` throws a
   `DomainException` unless the status is `SUBMITTED` ("…must be submitted by Exim before it is
   confirmed."). The detail page's `allowed['confirm']` must agree, so the button is hidden on
   Draft and Amended. `confirmAndPost()` inherits the rule.
3. **Change accounts** — new `ShipProvisionWorkflowService::changeAccounts(ShipProvision, array $lines)`:
   - Refuse unless the provision is Submitted and the user can `finance-shipment-provision-confirm`.
   - Accept only `spc_expense_main_acnt`, `spc_expense_sub_acnt` and `spc_provision_acnt`,
     keyed by cost line id. Ignore line ids that don't belong to this provision.
   - Check the new accounts against the ERP with the same `assertAccountsUsable` check Post uses
     (main exists, and main/sub/currency is an allowed combination).
   - Write only the changed lines through the repository. Never touch the header's
     submitted/modified-by stamps.
   - Write one activity-log entry listing old → new for each changed line.
4. **Detail page** (`ShipProvisionDetail` + `_detail-modals` / `_detail-actions`): add a "Change
   Accounts" button, shown while the provision is Submitted and the user may confirm. It opens a
   modal with one row per cost line: invoice, activity and amount as read-only text, then the three
   account inputs. On save, show a toast and refresh the page data.
5. **Tests** (Pest, SQLite): Finance can't submit or revoke; confirming from Draft or Amended is
   refused; `changeAccounts` updates only the account columns, leaves `spv_submitted_by` alone,
   is refused when the provision isn't Submitted or the user lacks the permission, and rejects
   unknown ERP accounts (mock `ShipAccountRepositoryInterface`).

## Calls made (correct if wrong)

- Applies to export provisions too: it's the same code and the same Finance role.
- Finance keeps `-provision-create/-edit/-delete`. They can still fix a draft, but can't submit it.
- PPN/PPh accounts aren't in the modal: the provision journal doesn't post them.

## Left to the builder

- Modal layout details. Use UI-module components, and Flux when the UI module has nothing suitable.
- Whether the modal uses free-text inputs (as the input page does) or a lookup. Default to free
  text with the ERP check on save.
