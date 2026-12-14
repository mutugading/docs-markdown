# Shipment: find a transaction's changes in the Activity Log Monitor

**Size:** small change. **Date:** 2026-12-11. **Status:** approved (approach C, Exim Front Office included).

## Why
Each Shipment child model (cost line, invoice, container, doc, item, …) logs itself, named by its own
field (activity code, invoice no.). Searching the Activity Log Monitor by the document number finds
only the header row, so a transaction's changes cannot be found. Legacy wrote one entry per
transaction covering all related tables.

## Goal
In the Activity Log Monitor, search by document number → see every change of that transaction,
header and lines, each with its old and new values. One save's rows can be viewed together.

**Non-goals:** a history tab on the Shipment detail pages; merging rows into one legacy-style entry.
**Anti-goal:** a change that ends up unlogged because it went through a path we didn't wrap.

## Approaches
- **A. Stamp the document number on every child log.** Smallest change; rows stay separate.
- **B. One combined entry per save (legacy style).** Per-row logging off, diff in `save()`. Every other
  write path (workflow, reversal, voucher repair, backfill) must be wrapped or its changes go unlogged.
- **C. A + shared batch id (picked).** A, plus every multi-row write fills the existing `batch_uuid`
  column and the monitor gets a "show all changes from this save" filter.

Picked **C**: search by document number works everywhere, the batch groups one save, and logging
stays on the models, so no write path can slip through.

## Scope: models and their document number
Both log names, `Shipment Control` and `Exim Front Office`.

| Document | Header (own number) | Children (reach the header through) |
|---|---|---|
| Provision | `ShipProvision.spv_trans_no` | `ShipProvisionInvoice/Doc/Container` → `provision`; `ShipProvisionCost` → `invoice.provision` |
| Settlement | `ShipBill.stl_trans_no` | `ShipBillInvoice/Doc/Container` → `bill`; `ShipBillCost` → `invoice.bill` |
| BIM | `ShipBim.sbm_esc_no` | `ShipBimNotify/CarrierRule/FreightHistory` → `bim` |
| Export SI | `ShipExportSi.ses_trans_no` | `ShipExportSiBim/Container/Cost/Doc/Edn` → `si` |
| Import File | `ShipImportFile.sif_trans_no` | `ShipImportContainer/Doc/Invoice` → `file`; `ShipImportItem` → `invoice.file` |
| Payment Request | `ShipPaymentRequest.spr_trans_no` | — |

`ShipBimTemplate` is per customer, not a document: left out.

## Design
1. **Document number on every log row.** A trait `LogsShipDocument`
   (`Modules/Finance/app/Models/Concerns/`) implements Spatie's `tapActivity()`. Each model above
   declares `logDocumentNumber(): ?string` (header: its own column; child: through the relation).
   The trait puts it in `properties.document` (the monitor already searches `properties`) and appends
   ` on {document}` to the description, e.g. `updated Rate of Settlement Cost Line 'FRT' on 202600012`.
   Because `tapActivity` runs for any `activity()->performedOn($model)`, the hand-written workflow
   entries get the number too.
   *My call:* the parent lookup is remembered per parent key for the request, so a save with 40
   lines doesn't run 80 extra queries. The relation path works for every write path, not only `save()`.
2. **Batch per multi-row write.** The `transaction()` method of the 7 Shipment repositories
   (Provision, Bill, Bim, ExportSi, ImportFile, ImportDoc, PaymentRequest) opens a Spatie `LogBatch`
   around the DB transaction (start/end in `try/finally`; Spatie's `withinBatch` leaves the batch open
   on an exception, which would leak into the next job on a queue worker). Every save, cancel and
   other multi-row write that goes through it shares one `batch_uuid`. Nested calls join the outer batch.
3. **Monitor (Core).** `ActivityLogMonitor` gets a `batch` filter (`#[Url(as: 'batch')]`), cleared by
   Reset. The detail modal shows "Show all changes from this save" when the row has a `batch_uuid`;
   clicking it closes the modal and sets the filter. Works for any module that uses batches.

## Tests
- Provision save with lines: child rows carry `properties.document` = the provision number and share
  one `batch_uuid`; the description ends `on {number}`.
- A child updated outside a save (plain `->update()`) still carries the number.
- Import item (two hops) carries the import file's number.
- Monitor: the `batch` filter returns only that batch's rows; the link sets it.

## Left to the builder
Wording of the link; exact memo mechanism.
