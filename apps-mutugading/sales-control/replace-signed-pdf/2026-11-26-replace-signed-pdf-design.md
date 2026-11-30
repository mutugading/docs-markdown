# Sales Control: Signer replaces the signed PDF before approval

## Why
After a Price Exception or Min Price request is signed, the Approver can ask for extra
pages to be added to the PDF. Today the Signer cannot change the file once the request is
Signed, so the request is stuck.

## Goal
While a request is **Signed** (not yet Approved), the Signer can upload a new PDF. The new file
becomes the request's document: the one the Approver opens and the one checked against its hash.

## Non-goals
- No separate list of extra files. There is still one current document per request.
- Approved, Rejected, Cancelled and Void requests stay locked, as they are today.
- No new notice to the Approver (they see the new file when they open the request).

## Anti-goal
Losing the original signed scan. A replacement must never overwrite it.

## Approaches considered
- **A. Replace, keep the old file (picked):** small change, nothing gets lost, and the
  replacement is recorded in the history.
- B. Plain overwrite: least work, but the signed board document is lost without a record.
- C. Extra attachments beside the scan: needs a new table and a file list on screen, which
  isn't needed because the Approver only asked for a fuller PDF.

## Design
- `ApprovalDocumentService::attach()`: allow the upload when the request is **Signed**; keep
  blocking **Approved**. For a replacement, store the new file under its own name
  (`{req_no}-r{revision}-{YmdHis}.{ext}`) so the old file stays on `minio_private`,
  untouched. Then update `scar_attach_path` / `scar_attach_hash` as usual.
- History: `SalesCtlApprRequest` already writes path and hash changes to the activity log
  (`LogsActivityWithDescription`, only changed fields). That log shows who replaced the file,
  when, and the old and new path and hash, so no new table is needed.
- The request stays **Signed**. The board fields and signer are unchanged, and the
  rule that the Signer cannot also be the Approver still applies.
- Screens: `PriceExceptionApproval` and `MinPriceApprovalManager`. The "Edit the board
  document" modal (`editingSigned`) also shows the file upload, with a note that it replaces
  the current PDF and the old one is kept. It uses the same permission as signing.
- Tests: a Signed request accepts a new upload, the old file still exists, path and hash
  change, and an activity log entry is written. An Approved request still refuses an upload.

## Left to the builder
The exact wording of the modal note, and whether `verify()` needs any change (expected: none).
