# Import BL — amend a cleared BL (design)

Status: approved 2026-12-18 · Size: small change

## Why
A BL is locked once it is Cleared (commit 55e49bbc0). Mistakes still turn up afterwards, such as a wrong customs
number, a duty reassessment, or wrong items or quantities. Today there is no way to fix them. The team needs a
controlled way to reopen a cleared BL and correct it.

## Goals
- A holder of a new permission can **amend** a Cleared or Closed BL. The amend asks for a reason, records it,
  and moves the BL back to **Submitted (PIB)**.
- From Submitted the BL is fully editable again (header, items, estimate, checklist replace/generate), and
  is marked Cleared again through the normal checks (PIB no., PIB date, SPPB no., SKB).

## Non-goals
- No new `AMENDED` status. The BL is a working document, not an approval chain; Submitted already means "editable,
  declared".
- No undoing downstream: posted vouchers stay as they are, the same as provision/bill amend.
  Saving the amended BL keeps today's behaviour: changed PIB no./date/SPPB are copied to every provision on it.

## Anti-goals
- The lock must not get weaker for everyone else. Without the permission, a cleared BL stays exactly as locked as today.
- An amend that leaves no record (the activity entry is always written, with or without a reason).

## Approaches
- **A. Full amend back to Submitted with a reason** (picked by the user): covers every kind of mistake and matches
  the provision/bill amend people already know.
- B. Customs numbers only, with the BL staying Cleared. Rejected because it can't fix items, quantities or duty.

## Design
- **Permission** `finance-shipment-import-file-amend`, created by an idempotent migration and added to
  `ShipmentRolesAndPermissionsSeeder`. *My call:* granted to no role (Super Admin only), handed out by hand,
  like `finance-shipment-voucher-clear`.
- **Service** `ShipImportFileService::amend(ShipImportFile $file, string $reason)`:
  - refuses unless the status is CLEARED or CLOSED. The reason is **optional**, capped at 500 characters (user's call);
  - checks the permission itself (a request that doesn't come from the button is refused too);
  - sets `sif_status = SUBMITTED_PIB`, writing directly rather than through `transitionTo()`, which stays forward-only
    for cleared BLs;
  - writes an activity log entry (log `Shipment Control`) with from-status, to-status and the reason.
    *My call:* no new column; the activity log is the record.
- **Enum**: unchanged rules. *My call:* add `isAmendable()` (CLEARED, CLOSED) so the button and service share one test.
- **Screen** (`ShipImportFileInput`, page header): on a locked BL, a holder of the permission sees an **Amend**
  button in the top action bar, directly **left of New Provision** (user's call). It opens a modal with an optional
  reason textarea (max 500); on confirm the page reloads in Submitted and the checklist refreshes (it already
  listens for status changes). The edit route already requires `-import-file-edit`; amend needs both.
- **Remove the Request Payment button** from the BL page header (user's call). Only the button goes; the payment
  request page and its `?sif=` prefill stay as they are.
- **Docs**: `Modules/Finance/docs/shipment-control.md` §3.3 and the permissions table.
- **Tests** (Pest): amend refused without permission / from Submitted or earlier / with a reason over 500 chars;
  amend from Cleared and Closed lands in Submitted with an activity entry (reason when given, none when blank);
  after amend, save and re-clear work; the Amend button shows only for the permission holder on a locked BL;
  the Request Payment button is gone.

## Left to the builder
Modal markup details, exact messages.
