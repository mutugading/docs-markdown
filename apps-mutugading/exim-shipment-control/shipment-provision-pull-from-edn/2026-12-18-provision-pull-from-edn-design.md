# Provision: Pull from EDN — design

## Why

Export shipments have no SI in the new system yet, so "Pull from SI" has nothing to
pull. Legacy filled the export header from the delivery note (`ShipCommonFunction::addDo()`
in mgthris). This brings that back as a fallback next to "Pull from SI".

## Goals

- A **Pull from EDN** button in the provision header actions.
- Attaching an EDN through it adds the document (as today) **and** fills the export header.
- The EDN picker shows the ERP numbers people match on (ESC, STA, SI No.).

## Non-goals

- No change to the import (PO) picker.
- No "Pull from EDN" button on the bill screen (it only gets the new picker columns).
- Attaching from the Documents section keeps today's behaviour: it never touches the header.

## Approaches

- **A. One shared picker opened in "pull" mode** — *picked.* Least new code; the
  column change reaches the bill screen too, which is where ESC/STA/SI help most.
- B. Every attach fills empty header fields (closest to legacy) — rejected: attaching from
  Documents would silently change a header that came from SI.
- C. A separate provision-only picker — rejected: duplicates the picker table, bill gets nothing.

## Design

**Button** — `_provision-header.blade.php`, beside "Pull from SI". Shown only when editable,
new (`$transNo === null`), export, and no SI linked (`blank($form['ses_sys_id'])`).

**Opening** — new `openEdnPullPicker()` on `ShipProvisionInput`:
- No customer chosen → error on `form.customer_code` ("Choose the customer first."), picker
  stays closed (legacy's "Select Customer First!").
- Otherwise set `$docPickerFillsHeader = true` and open the existing doc picker. The candidate
  query already filters by `customer_code`.
- `openDocPicker()` (the Documents button) sets the flag back to `false`; closing the picker clears it.

**Attaching** — `attachDoc()` when the flag is on, after adding the document, fills from that row,
overwriting what is there (legacy did the same):

| Header field | EDN row key |
|---|---|
| `si_no` | `si_no` |
| `peb_type` | `peb_type` |
| `destination` | `destination` |
| `inco_term` | `inco_term` |
| `ein_no` | first number from `exportInvoiceNumbersFor([doc_no])`, only if one exists; silent otherwise (usually none until month end) |

Success toast: "Filled from {doc_no}."

**Picker columns (export only, shared with the bill screen)** — Document, ESC, STA, SI No.,
Destination, Customer. Customer has a fixed width, is cut to one line, and shows the full name
on hover (`title`). The value column is dropped for export. Import columns are unchanged. The
empty-state `colspan` follows the new column count.

## Calls I made (check these)

- If the pulled EDN is already attached, the header is still filled and there is no "already
  attached" error. Pulling again is how you refresh the header.
- The flag lives on the component, so it is not in the bill screen's picker. The bill screen
  keeps today's attach behaviour.

## Left to the builder

- Name of the flag and the exact error copy.
- Tests: pull fills the header; Documents attach does not; no customer means an error and no
  picker; EIN filled when the lookup returns one and left alone when it doesn't; the button is
  hidden once an SI is linked.
