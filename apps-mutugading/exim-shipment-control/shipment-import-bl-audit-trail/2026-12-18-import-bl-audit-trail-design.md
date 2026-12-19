# Import BL audit trail — design (short)

## Intent

The import BL screen gets the same ⓘ audit-trail button the provision and bill pages have: hover it and see who
created, last changed, submitted, cleared and amended this BL, and when, as logins. Today the BL only stores who
created and last modified it; the status moves are only in the activity log.

## Goals

- ⓘ button on the BL input screen showing: Created, Last Modified, Submitted (PIB), Cleared, Amended — each as
  `login · dd Mon YYYY HH:mm`. Steps with nothing recorded are left out, like provision.
- The status steps are stored on the BL itself, so the trail does not depend on the activity log being on.

## Non-goals

- No amend reason in the tooltip (it stays in the activity log, where Amend already writes it).
- No new column on the BL list page.
- No Closed step: nothing in the code moves a BL to Closed today.
- No backfill (decided 2026-12-18): BLs moved before the deploy show only Created and Last Modified until their
  next status move.

## Approaches

- A. Created + Last Modified only — no DB change, but no submitted/cleared info.
- **B. New columns stamped on each status move, like provision (picked).** Matches provision; the trail survives
  the activity log being turned off. Past BLs are left as they are.
- C. Read the steps from the activity log at display time — no migration, but tied to the activity log being on.

## Design (B)

- **Columns** on `ship_import_file` (`oracle_mgthris`): `sif_submitted_by`, `sif_submitted_at`, `sif_cleared_by`,
  `sif_cleared_at`, `sif_amended_by`, `sif_amended_at`. `*_by` is `string(30)` holding `auth()->id()`
  (`hmemd_sys_id`), like `spv_submitted_by`. New migration, guarded with `hasColumn`, the usual
  `DISABLE_MIGRATIONS` key, SQLite-safe.
- **Stamping** in `ShipImportFileService`:
  - `transitionTo(SUBMITTED_PIB)` stamps submitted; `transitionTo(CLEARED)` stamps cleared. Latest move wins.
  - `amend()` stamps amended (latest wins) and leaves the submitted/cleared stamps alone — they say when those
    steps last happened; re-clearing after an amend re-stamps cleared.
  - Moving an editable BL back to Draft/Estimated keeps the stamps (history, not current state).
- **Screen**: `ShipImportFileInput::auditTrail()` (computed) builds the five steps through
  `ShipPrintService::auditTrail()` and the shared `partials/_audit-trail.blade.php`. The ⓘ sits beside the status
  badge in the Customs documents card, shown only on a saved BL.
- **Docs**: `Modules/Finance/docs/shipment-control.md` notes the new columns and the trail.
- **Tests** (Pest, SQLite): stamping on submit/clear/amend, back-to-draft keeps stamps, the tooltip lists the steps
  with logins.

## Left to the builder

- Whether the model needs the columns in `$fillable` / `casts` (datetime) — follow the model's existing pattern.
