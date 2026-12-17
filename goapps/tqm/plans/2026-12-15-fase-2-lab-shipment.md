# TQM Fase 2 (Lab trial, shipment, print) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close gate G2 (ACCEPTANCE 2.1–2.2). COLOR requests go to a lab (Masterbatch handles internal trials itself, K4), get per-variant OK/NOT OK results, and OK variants can spawn a SAMPLE (K1). Both types then get sent and despatched, with printable documents and attachments.

**Architecture:** Same module in `services/finance` (TQ-01). Contract first: one proto task, then backend tasks that extend the existing `tqmsample` state machine (the request status column already allows `LAB_TRIAL`, `RESULT`, `READY_TO_SEND`, `DESPATCHED`). Lab trials, variants, shipments and attachments are new `tqm_sample_*` tables. Print is browser print-to-PDF from frontend pages: no PDF library is added.

**Tech Stack:** Go 1.26, Postgres 18, pgx v5, golang-migrate (UTC-timestamp names), `shopspring/decimal`, MinIO via `internal/infrastructure/storage` (already used by `costattachment`), testcontainers (`internal/testutil/pgcontainer`, `INTEGRATION_TEST=true`), Next.js 16 / React 19 / TanStack Query / shadcn, vitest, CSS `@media print`.

**Spec:** `docs-markdown/goapps/tqm/`: PRD.md (§3a K1/K4/K5, §4, §6, F2.2, F2.6, F3, F4), DECISIONS.md (TQ-02, TQ-03, TQ-05), LEGACY-MAP.md (L2 TQMCDM06/07/08/10/11/12, L3), CONTEXT.md §3–§5, BACKLOG.md "Temuan review fase 0".

## Global Constraints
- Branch `feat/tqm-sample-lab`, created from `origin/main` in `goapps-shared-proto`, `goapps-backend`, `goapps-frontend`. Work in the main checkouts (not `.wt-tqm`). Never push; one PR per repo at the end, after the owner says yes.
- Toolchain: `export PATH=$HOME/.local/go/bin:$HOME/go/bin:$PATH`.
- Commits `[Q0xx] ...`, per-path `git add` (never `-A`). No stash/reset/rebase/force-push without asking. Docs: edit TASKS/ARCHIVE/ACCEPTANCE in each task's last step, commit `docs-markdown` only after the owner says yes.
- **Codegen drift:** `make gen-all` rewrites unrelated generated files. Commit only `gen/finance/v1/tqm_sample_*`, `gen/openapi/finance/v1/tqm_sample_*`, `src/types/generated/finance/v1/tqm_sample_*`; `git restore` the rest. Never hand-edit generated code.
- Proto: `buf format -w && buf lint && make breaking` before every proto commit. Additive only.
- Migrations: create with `make migrate-create NAME=...` (UTC timestamp). Up + down, idempotent, `make migration-lint`. R8: before merge, every new migration must be newer than the newest on `origin/main`; rename on conflict. Round-trip only on testcontainers or a scratch DB.
- IAM down migrations delete in FK order: `role_permissions` → `menu_permissions` → `mst_permission`, and restore menus rather than deleting the ones 000102 owns.
- Money and weight: `NUMERIC(18,6)`, `decimal.Decimal`, `string` in proto; no float anywhere, frontend included.
- Document numbers only from `tqm_sample_doc_counter` in the same tx as the status change (TQ-03), each behind a UNIQUE constraint. Every request status change goes through `tqm.Transition`, writes `tqm_sample_request_history`, and emits audit (`TQM_SAMPLE_REQUEST`).
- Shade from lab results stays text (`shade_code`/`shade_name`); TQM never writes `cost_erp_shade` (TQ-05).
- Backend done = `goapps-backend/CLAUDE.md` §14 pre-flight. Frontend done = `npx tsc --noEmit && npm run lint && npx vitest run <new tests>`.
- No CPR table changes, no ppc calls, no new service or infra.

## Decisions taken in this plan (flip any before execution)
1. **Who works a lab trial:** internal supplier (`tqm_sample_supplier.is_internal`) → `TQM_SAMPLE_LAB` or OFFICER; external supplier → OFFICER only (legacy TQMCDM07: TQM/TFO/TWT receive from outside suppliers). A LAB user lists only internal-supplier trials.
2. **One open trial per request.** Retry = a new trial row after the previous one is DONE (`RESULT` → `LAB_TRIAL`). Variants belong to a trial; a retry starts empty.
3. **Numbers (K5/TQ-03):** send-to-lab issues `TQM_SUPP`, completing a trial issues `TQM_RECV`, sending a COLOR result to marketing issues `TQM_MKT`, all `TQM/NNN/<roman month>/YYYY` with a per-kind yearly counter. A SAMPLE shipment has no own number (legacy despatch used the SMA number).
4. **One shipment per request** (UNIQUE `request_id`). A second send (shade card first, bobbin later) becomes a new request or a phase-3 change. `ponytail:` in the migration.
5. **Shipment items** reference either a lab variant (COLOR) or an advice item (SAMPLE); phase 3 feedback hangs off `tqm_sample_shipment_item`.
6. **Revise stays limited to SUBMITTED/APPROVED/REJECTED.** Once a trial starts, the request can only move forward or be cancelled. Cancel extends to `LAB_TRIAL`, `RESULT`, `READY_TO_SEND` (open trial → `CANCELLED`); never after `DESPATCHED`.
7. **Print = HTML + `@media print`, browser "Save as PDF".** No Go/JS PDF dependency. Layout gets approved against legacy printouts (CDM001–009, TQMRND01/02) at G2.2; ask TQM for samples now, don't block the build on them.
8. **Despatch rate currency:** `rate_per_kg` + `currency_code` (CURRENCY lookup), default `IDR`. Despatch cost is not computed (PRD doesn't ask for it).
9. **Notifications:** the requester is notified on `COMPLETE_LAB` and `DESPATCH` via the existing `Notifier`. MB gets no push; they work from the lab task list.
10. **Attachments** (deferred from phase 1, decision 5): per request, optionally tied to a lab variant; image/* or PDF, max 10 MB, stored under `tqm-sample/{request_id}/{uuid}-{name}`.

## Review Focus
1. **Lab scoping (K4):** a LAB user acting on an external-supplier trial, or listing trials, must get `PermissionDenied`/filtered results; an OFFICER can act on both. Test owned by Q020.
2. **Two actors on one trial:** MB completes the trial while the officer cancels the request. Exactly one wins; the request and trial row are both locked `FOR UPDATE` in the same tx. Test owned by Q020.
3. **Roman-month numbers at boundaries:** a send on 2026-12-31 23:30 UTC (= 2027-01-01 WIB) gives `TQM/001/I/2027`; three kinds interleaved never share a sequence. Test owned by Q020.
4. **Create SAMPLE from a variant that isn't OK**, belongs to another request, or comes from a trial of a cancelled COLOR → `InvalidArgument`. Two clicks create two drafts (allowed, drafts are cheap), but `source_variant_id` must FK-resolve. Test owned by Q021.
5. **Despatch numbers:** weight `0`, negative rate, 13-digit weight, unknown courier or currency → `InvalidArgument`; a despatched shipment cannot be edited. Test owned by Q022.

---

### Task 1 (Q026): Phase 2 contract + IAM permissions
**Model:** opus (every later task depends on these names)

**Files:**
- Create: `goapps-shared-proto/finance/v1/tqm_sample_lab.proto`, `goapps-shared-proto/finance/v1/tqm_sample_shipment.proto`, `goapps-shared-proto/finance/v1/tqm_sample_attachment.proto`
- Modify: `goapps-shared-proto/finance/v1/tqm_sample_request.proto` (one RPC)
- Create: `goapps-backend/services/iam/migrations/postgres/<ts>_seed_tqm_sample_phase2_permissions.{up,down}.sql` + `migrations_tqm_sample_phase2_test.go`
- Modify: `goapps-backend/services/finance/internal/delivery/grpc/auth_interceptor.go`, `permission_coverage_test.go`, `tqm_sample_permission_map_test.go`, `cmd/server/main.go` + `internal/delivery/httpdelivery/gateway.go` (register 3 new services with Unimplemented stubs)

**Interfaces (Produces):**
- `TqmSampleLabService`: `SendTqmSampleToLab` (request_id, supplier_id, ref_name, ref_code, matching_product, poy_kg string, qty_bobbin int32, expected_status), `AcceptTqmSampleLabTrial(trial_id)`, `SaveTqmSampleLabResults(trial_id, repeated variant)`, `CompleteTqmSampleLabTrial(trial_id, note)`, `ListTqmSampleLabTrials(page, page_size, status, supplier_id, search)`, `ListTqmSampleLabTrialsByRequest(request_id)`.
  Variant: `variant_id, dev_no, dev_name, shade_code, shade_name, dosing_range, mb_ldr, tr_no, result (enum OK|NOT_OK|UNSPECIFIED), notes`. Trial: `trial_id, request_id, request_no, trial_no, receipt_no, status (SENT|ACCEPTED|DONE|CANCELLED), supplier {id, code, name, is_internal}`, the send fields, `accepted_at/by, completed_at/by, repeated variants`.
- `TqmSampleShipmentService`: `CreateTqmSampleShipment(request_id, subject, recipient_user_id, notes, repeated variant_ids, repeated advice_item_ids, expected_status)`, `UpdateTqmSampleShipment(shipment_id, subject, notes, items)` (READY only), `DespatchTqmSampleShipment(shipment_id, courier, ship_address, package_count int32, dimensions, gross_weight_kg, rate_per_kg, currency_code, despatch_date YYYY-MM-DD)`, `GetTqmSampleShipmentByRequest(request_id)`, `ListTqmSampleShipments(page, page_size, status, search)`.
- `TqmSampleAttachmentService`: `UploadTqmSampleAttachment(request_id, variant_id?, filename, mime_type, bytes content)`, `ListTqmSampleAttachments(request_id)`, `GetTqmSampleAttachmentDownloadURL(attachment_id)`, `DeleteTqmSampleAttachment(attachment_id)`. Shape mirrors `cost_attachment.proto`.
- Request service: `CreateTqmSampleFromColor(color_request_id, variant_id)` → `CreateTqmSampleRequestResponse` shape.
- HTTP routes under `/api/v1/finance/tqm-sample/{lab-trials,shipments,attachments}`.
- Permissions (`finance.tqmsample.*`): `labtrial.{view,create,confirm,update,submit}` (create = send, confirm = accept, update = save results, submit = complete), `shipment.{view,create,update,send}` (send = despatch), `attachment.{view,create,delete}`. `CreateTqmSampleFromColor` maps to `request.create`.
- Grants: OFFICER all; LAB `labtrial.{view,confirm,update,submit}`, `attachment.{view,create}`; DESPATCH `shipment.{view,update,send}`, `attachment.view`; REQUESTER and APPROVER `labtrial.view`, `shipment.view`, `attachment.{view,create}`; SUPER_ADMIN all. Menus `TQM_SAMPLE_LAB_TRIAL` (→ `labtrial.view`) and `TQM_SAMPLE_DESPATCH` (→ `shipment.view`) set active; drop their `request.view` menu link. Role descriptions for LAB/DESPATCH lose "(read-only until phase 2)".

- [ ] **Step 1:** Create branch `feat/tqm-sample-lab` from `origin/main` in the three repos.
- [ ] **Step 2:** Write the three protos + the request RPC; `buf format -w && buf lint && make breaking` → green.
- [ ] **Step 3:** `make gen-all`, keep only TQM gen files (drift rule).
- [ ] **Step 4: Failing tests.** `TestTqmSamplePermissionMap` gains a table `{method → exact permission}` for every TQM method (old + new), closing the BACKLOG finding "only checks the prefix". Coverage counts move by the number of new RPCs (16). IAM test `TestTqmSamplePhase2Migration`: up → LAB user's menu tree has TQM → Sample → Lab Trial; DESPATCH user has Pengiriman; LAB lacks `labtrial.create`; down → menus inactive again, 0 `labtrial.*` permissions; up again OK.
- [ ] **Step 5:** Write the IAM migration and permission-map entries; stub handlers return Unimplemented; register services + gateway.
- [ ] **Step 6:** `go test ./internal/delivery/grpc/ -run 'TqmSample|Permission'` and `INTEGRATION_TEST=true go test ./migrations/postgres/ -run TqmSamplePhase2` (in iam) → PASS; `make migration-lint`.
- [ ] **Step 7:** Commit proto, backend (gen + IAM + stubs), frontend (gen): `[Q026] ...`.

---

### Task 2 (Q020): Lab trial backend
**Model:** opus (state machine extension, actor scoping, three counters, locking)

**Files:**
- Create: `services/finance/migrations/postgres/<ts>_create_tqm_sample_lab.{up,down}.sql` + `migrations_tqm_sample_lab_test.go`
- Modify: `internal/domain/tqmsample/{status.go,transition.go,transition_test.go,number.go,number_test.go,repository.go}`
- Create: `internal/domain/tqmsample/lab.go`, `lab_test.go`
- Create: `internal/application/tqmsample/lab.go`, `lab_test.go`
- Create: `internal/infrastructure/postgres/tqm_sample_lab_repository.go`, `tqm_sample_lab_integration_test.go`
- Create: `internal/delivery/grpc/tqm_sample_lab_handler.go` (replaces the stub), `tqm_sample_lab_handler_test.go`

**Schema:**
- `tqm_sample_lab_trial(trial_id BIGSERIAL PK, request_id FK, trial_no VARCHAR(30) UNIQUE NOT NULL, receipt_no VARCHAR(30) UNIQUE, status VARCHAR(10) CHECK IN ('SENT','ACCEPTED','DONE','CANCELLED'), supplier_id FK tqm_sample_supplier, ref_name VARCHAR(200), ref_code VARCHAR(60), matching_product VARCHAR(200), poy_kg NUMERIC(18,6), qty_bobbin INT CHECK >= 0, sent_at/by, accepted_at/by, completed_at/by, note VARCHAR(2000))` + partial UNIQUE `(request_id) WHERE status IN ('SENT','ACCEPTED')`.
- `tqm_sample_lab_result(variant_id BIGSERIAL PK, trial_id FK ON DELETE CASCADE, dev_no VARCHAR(30) NOT NULL, dev_name VARCHAR(200), shade_code VARCHAR(60), shade_name VARCHAR(300), dosing_range VARCHAR(100), mb_ldr VARCHAR(100), tr_no VARCHAR(60), result VARCHAR(6) CHECK IN ('OK','NOT_OK') NULL, notes VARCHAR(2000), UNIQUE (trial_id, dev_no))`.
- Add FK `tqm_sample_request.source_variant_id → tqm_sample_lab_result(variant_id)`; drop the "No FK until phase 2" comment.

**Interfaces:**
- Produces (domain):
  - Actions `ActionSendToLab="SEND_TO_LAB"`, `ActionCompleteLab="COMPLETE_LAB"` (request transitions); trial-only `ActionAcceptLab="ACCEPT_LAB"`, `ActionSaveResults="SAVE_RESULTS"` (history rows with unchanged status).
  - `RoleLab = "TQM_SAMPLE_LAB"`, `RoleDespatch = "TQM_SAMPLE_DESPATCH"`.
  - `type Subject struct{ Type Type; Status Status; OwnerUserID string; LabInternal bool }`; `Transition(a Action, s Subject, actor Actor) (Status, error)` replaces the old signature (update phase 1 callers and tests). `rule` gains `types []Type` (empty = both) and `who` (`whoOwner`, `whoApprover`, `whoOfficer`, `whoLab`, `whoDespatch`).
  - Rules added: SEND_TO_LAB `{APPROVED, RESULT} → LAB_TRIAL`, COLOR, officer; COMPLETE_LAB `LAB_TRIAL → RESULT`, COLOR, lab (internal: LAB or OFFICER; external: OFFICER). Cancel `from` adds `LAB_TRIAL, RESULT, READY_TO_SEND`.
  - `CanWorkTrial(actor Actor, internal bool) bool`; `type LabTrial`, `type LabVariant`, `(t *LabTrial) Accept/SaveResults/Complete(actor, now) error` with `ErrInvalidTransition` for wrong trial status; `Complete` requires ≥1 variant and every variant's `result` set (`ErrLabIncomplete`).
  - `DocKind` constants `DocKindSupp="TQM_SUPP"`, `DocKindRecv="TQM_RECV"`, `DocKindMkt="TQM_MKT"`; `FormatTqmNo(seq, month, year int) string` → `TQM/007/XII/2026`.
- Produces (repo): `TxRepository` gains `GetTrialForUpdate(ctx, trialID) (*LabTrial, error)`, `OpenTrial(ctx, requestID) (*LabTrial, error)`, `SaveTrial(ctx, *LabTrial) error` (replaces variants); `Repository` gains `ListTrials(ctx, LabFilter) ([]*LabTrial, int64, error)` (`LabFilter.InternalOnly bool`), `TrialsByRequest(ctx, requestID)`, `VariantByID(ctx, id) (*LabVariant, int64 /*requestID*/, error)`.
- Produces (application): `LabHandler` with `Send(ctx, SendToLabCommand)`, `Accept`, `SaveResults`, `Complete` (each one tx: lock request then trial, in that order, to avoid deadlock).

- [ ] **Step 1: Failing domain tests.** `TestTransition_Table` extended to the new actions × all statuses × 9 actors (incl. LAB, DESPATCH, and LAB on external). `TestFormatTqmNo`: `(7,12,2026)→"TQM/007/XII/2026"`, `(1000,4,2027)→"TQM/1000/IV/2027"`. `TestLabTrial_Complete`: no variants / one unset result → `ErrLabIncomplete`; DONE trial → `ErrInvalidTransition`.
- [ ] **Step 2:** `go test ./internal/domain/tqmsample/` → FAIL. Implement. → PASS.
- [ ] **Step 3: Failing integration tests** (`INTEGRATION_TEST=true`): `TestTqmSampleLab_Flow` (send → `TQM/001/<m>/<y>`, trial SENT, request LAB_TRIAL; accept; save 2 variants; complete → `receipt_no` from the TQM_RECV counter, request RESULT; retry → second trial, first stays DONE); `TestTqmSampleLab_InternalScope` (LAB on external → PermissionDenied, list as LAB returns only internal); `TestTqmSampleLab_CompleteVsCancelRace` (exactly one wins); `TestTqmSampleLab_NumberingWIB` (clock 2026-12-31 23:30 UTC → `TQM/001/I/2027`); `TestTqmSampleLab_SecondOpenTrial` (send while one is open → FailedPrecondition, guarded by the partial unique index too); migration up/down/up.
- [ ] **Step 4:** Implement migration, repo, application, handler (error mapping as in `tqm_sample_request_handler.go`). Notifier is called on COMPLETE_LAB.
- [ ] **Step 5:** `go test -race -count=1 ./internal/... -run 'TqmSample'` and integration run → PASS; §14 pre-flight.
- [ ] **Step 6:** Commit `[Q020] ...`.

---

### Task 3 (Q021): Create SAMPLE from a COLOR variant (K1, F2.6)
**Model:** sonnet

**Files:**
- Modify: `internal/application/tqmsample/create.go` (+ test), `internal/delivery/grpc/tqm_sample_request_handler.go` (+ test), `internal/infrastructure/postgres/tqm_sample_request_integration_test.go`

**Interfaces:**
- Consumes: `Repository.VariantByID` (Q020), existing `CreateHandler`.
- Produces: `CreateFromColorHandler.Handle(ctx, colorRequestID, variantID int64, actor Actor) (*Request, error)` → new SAMPLE DRAFT with customer (code/name/prospect) from the COLOR, one advice item: `product_name` = COLOR `product`, `shade_code/shade_name` = variant, `source_request_id`, `source_variant_id`. Actor rule = `CanDuplicate`.

- [ ] **Step 1: Failing tests:** `TestTqmSampleCreateFromColor` (happy path fields copied; history `CREATE`); rejects: variant NOT_OK / result unset, variant of another request, COLOR CANCELLED, request is SAMPLE → InvalidArgument; missing variant → NotFound.
- [ ] **Step 2:** Implement; run → PASS; pre-flight.
- [ ] **Step 3:** Commit `[Q021] ...`.

---

### Task 4 (Q022): Shipment + despatch backend (F4.1, F4.2)
**Model:** sonnet

**Files:**
- Create: `migrations/postgres/<ts>_create_tqm_sample_shipment.{up,down}.sql` + test
- Create: `internal/domain/tqmsample/shipment.go` (+ test), `internal/application/tqmsample/shipment.go` (+ test), `internal/infrastructure/postgres/tqm_sample_shipment_repository.go` (+ integration test), `internal/delivery/grpc/tqm_sample_shipment_handler.go` (+ test)
- Modify: `internal/domain/tqmsample/{status.go,transition.go,transition_test.go}`

**Schema:** `tqm_sample_shipment(shipment_id PK, request_id FK UNIQUE, shipment_no VARCHAR(30) UNIQUE NULL, status CHECK IN ('READY','DESPATCHED'), subject VARCHAR(30), recipient_user_id/name, notes, courier VARCHAR(30), ship_address VARCHAR(1000), package_count INT CHECK > 0, dimensions VARCHAR(100), gross_weight_kg NUMERIC(18,6) CHECK > 0, rate_per_kg NUMERIC(18,6) CHECK >= 0, currency_code VARCHAR(10) DEFAULT 'IDR', despatch_date DATE, despatched_by, created_*/updated_*)`; `tqm_sample_shipment_item(item_id PK, shipment_id FK CASCADE, variant_id FK NULL, advice_item_id FK NULL, CHECK (num_nonnulls(variant_id, advice_item_id) = 1))`. `ponytail:` comment on the UNIQUE `request_id` (decision 4).

**Interfaces:**
- Produces: actions `ActionShip="SHIP"` (`RESULT → READY_TO_SEND` for COLOR, `APPROVED → READY_TO_SEND` for SAMPLE, officer) and `ActionDespatch="DESPATCH"` (`READY_TO_SEND → DESPATCHED`, DESPATCH or OFFICER). `ShipmentHandler.Create/Update/Despatch`. COLOR ship issues `TQM_MKT` → `shipment_no`; items must be OK variants of the latest DONE trial; SAMPLE items must be that request's advice items; ≥1 item. Despatch validates `subject` (SEND_SUBJECT), `courier` (COURIER), `currency_code` (CURRENCY) against active lookups; `ship_address` defaults to the advice `ship_address` for SAMPLE. Notifier on DESPATCH.

- [ ] **Step 1: Failing tests:** transition table rows for SHIP/DESPATCH; `TestTqmSampleShipment_ColorFlow` (`TQM/00N/...` number, items = OK variants, NOT_OK variant → InvalidArgument); `TestTqmSampleShipment_SampleFlow` (no number, advice items); `TestTqmSampleShipment_DespatchValidation` (Review Focus 5 cases); `TestTqmSampleShipment_UpdateAfterDespatch` → FailedPrecondition; `TestTqmSampleShipment_Duplicate` (second create → AlreadyExists); migration up/down/up.
- [ ] **Step 2:** Implement; run unit + integration → PASS; pre-flight.
- [ ] **Step 3:** Commit `[Q022] ...`.

---

### Task 5 (Q027): Attachments backend (F2.2, lab photos)
**Model:** sonnet. Lazier alternative: drop attachments until TQM asks for them; the PRD lists them only under F2.2.

**Files:**
- Create: `migrations/postgres/<ts>_create_tqm_sample_attachment.{up,down}.sql`, `internal/application/tqmsample/attachment.go` (+ test), `internal/infrastructure/postgres/tqm_sample_attachment_repository.go`, `internal/delivery/grpc/tqm_sample_attachment_handler.go` (+ test)

**Schema:** `tqm_sample_attachment(attachment_id PK, request_id FK CASCADE, variant_id FK NULL, filename VARCHAR(255), mime_type VARCHAR(100), size_bytes BIGINT CHECK (size_bytes BETWEEN 1 AND 10485760), storage_key VARCHAR(500) UNIQUE, uploaded_by, created_at)`.

**Interfaces:** Consumes `storage.Service` (PutObject/RemoveObject/presign, as `costattachment`). Produces `AttachmentHandler.Upload/List/DownloadURL/Delete`. Upload refuses mime other than `image/*` or `application/pdf`, and a `variant_id` not under `request_id`. Delete: uploader or OFFICER. Reuse `costattachment.sanitizeFilename` by exporting it, not copying.

- [ ] **Step 1: Failing tests:** `TestTqmSampleAttachment_Upload` with a fake storage: 10 MB + 1 → InvalidArgument; `text/html` → InvalidArgument; DB insert fails → object removed; delete by another non-officer → PermissionDenied.
- [ ] **Step 2:** Implement; run → PASS; pre-flight.
- [ ] **Step 3:** Commit `[Q027] ...`.

---

### Task 6 (Q024): Frontend lab trial, shipment, despatch, attachments
**Model:** sonnet

**Files:**
- Create: BFF routes under `src/app/api/v1/finance/tqm-sample/{lab-trials,shipments,attachments}/...` (same `handle(...)` pattern as `requests/[requestId]/approve/route.ts`), `requests/[requestId]/from-color/route.ts`
- Create: `src/types/finance/tqm-sample-lab.ts`, `tqm-sample-shipment.ts` (normalizers, decimals as strings) + tests; `src/hooks/finance/use-tqm-sample-lab.ts`, `use-tqm-sample-shipment.ts`, `use-tqm-sample-attachment.ts`
- Create: pages `src/app/(dashboard)/tqm/sample/lab-trials/` (task list: status filter, LAB sees internal only), `src/app/(dashboard)/tqm/sample/despatch/` (READY queue + despatch dialog)
- Create: `src/components/tqm/sample/request/{lab-section.tsx,lab-results-editor.tsx,shipment-section.tsx,despatch-dialog.tsx,attachments-section.tsx}`
- Modify: `request-detail-client.tsx` (sections + "Buat SAMPLE" on OK variants), `src/lib/tqm/request-actions.ts` (+ test) mirroring the new rules

- [ ] **Step 1: Failing tests:** `request-actions.test.ts` cases: SEND_TO_LAB for officer on APPROVED COLOR only; COMPLETE_LAB for LAB only when trial internal; SHIP/DESPATCH per role; normalizer tests keep `"0.000001"` exact.
- [ ] **Step 2:** Implement routes, hooks, pages, sections. Mutations never auto-retry (phase 1 rule).
- [ ] **Step 3:** In the browser, with OFFICER, LAB, DESPATCH and REQUESTER users: COLOR → lab (internal) → MB accepts and completes → ship → despatch; SAMPLE → ship → despatch; create SAMPLE from an OK variant.
- [ ] **Step 4:** `npx tsc --noEmit && npm run lint && npx vitest run <new tests>` → green. Commit `[Q024] ...`.

---

### Task 7 (Q023): Printable documents (F4.3)
**Model:** sonnet

**Files:**
- Create: `src/app/(dashboard)/tqm/sample/print/{request,lab-trial,advice,label}/[id]/page.tsx` + `src/components/tqm/sample/print/{print-shell.tsx,print.css}`
- Modify: detail page and lab/shipment sections: "Cetak" buttons opening the print route in a new tab

**Content:** Sample Development Format (COLOR header + customer vs MGT specs), surat ke supplier (trial no, supplier, ref, POY kg, qty bobbin), Sample Advice (SAMPLE header, items, technical properties, total in currency decimals), label (request no, customer, address, packages, weight). Data from existing GET hooks; `print-shell` hides app chrome via `@media print`, A4, calls `window.print()` on a button (not on load).

- [ ] **Step 1: Failing test:** vitest render of the advice page with a 2-item fixture: total `"1,234.5600"` for USD (4 decimals rule from phase 1), all 16 technical-property labels present.
- [ ] **Step 2:** Implement; check each page in Chrome print preview (A4, no nav/sidebar).
- [ ] **Step 3:** Lint/typecheck/vitest green. Commit `[Q023] ...`.
- [ ] **Step 4:** Send the four PDFs to TQM with the legacy printouts side by side; layout changes they ask for are follow-up commits under Q023. G2.2 closes on their approval.

---

## Execution
- Subagent-driven. Batched reviews: after Q026 (contract, opus reviewer), after Q020+Q021 (opus), after Q022+Q027, after Q024+Q023; then one final opus whole-branch review.
- Order: Q026 → Q020 → Q021 → Q022 → Q027 → Q024 → Q023. Q027 can run in parallel with Q020–Q022 (only touches its own tables).
- Before any phase-2 merge: G1 1.1 (TQM approves the lookup CSV) and 1.5 (phase 1 browser demo) should be closed. ACCEPTANCE blocks *starting* phase 2 until they are; the owner decides whether to start anyway.
- Stop and report after each task. Each task's last step: TASKS → ARCHIVE line, ACCEPTANCE evidence where it closes a criterion (2.1 by Q020+Q024, 2.2 by Q023).
