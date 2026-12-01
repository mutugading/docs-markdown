# TQM Fase 1 (Master data & Development Request) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close gate G1 (ACCEPTANCE 1.1–1.5). Ship the TQM master data (lookup, base color, color, supplier) with Oracle import, the Development Request (COLOR + SAMPLE) with system numbering and a per-role state machine, Head of TQM approval, and the frontend for all of it.

**Architecture:** Module inside `services/finance` (TQ-01), contract-first. Phase 0 already shipped the proto, the stub handlers, the full permission map, `tqm_sample_doc_counter` (000612), `mst_customer` (000613) and IAM 000102/000103. This phase replaces the stubs with real domain → application → postgres → delivery code. The frontend gets BFF routes plus pages under `/tqm/sample/*` and `/finance/master/customers`.

**Tech Stack:** Go 1.26, Postgres 18, pgx v5, golang-migrate, `shopspring/decimal` (already in finance go.mod), `services/shared/excel`, testcontainers (`internal/testutil/pgcontainer`), Oracle read-only (MGTDAT), Next.js 16 / React 19 / TanStack Query / shadcn, vitest.

**Spec:** `docs-markdown/goapps/tqm/`: CONTEXT.md, PRD.md (§3a K1–K10, §4, §6, F1, F2), DECISIONS.md (TQ-02, TQ-03, TQ-04, TQ-05, TQ-07), LEGACY-MAP.md (L1, L2, L3, L6), TASKS.md (Q010–Q015), BACKLOG.md ("Temuan review fase 0").

## Global Constraints
- Work only in the worktrees `/home/mike/Projects/goapps/.wt-tqm/{goapps-shared-proto,goapps-backend,goapps-frontend}`, on local branch `feat/tqm`. **Never push.** Never touch the main checkouts.
- Toolchain: `export PATH=$HOME/.local/go/bin:$HOME/go/bin:$PATH`.
- Commits look like `[Q0xx] ...`. Use per-path `git add` (never `-A`). No stash, reset, rebase or force-push. Docs (`docs-markdown`): edit TASKS/ARCHIVE/ACCEPTANCE in each task's last step but **commit only after the owner says yes**.
- **Codegen drift:** `make gen-all` rewrites ~100 backend and ~70 frontend generated files that have nothing to do with TQM (the local plugin versions differ). Commit only the generated files of the protos you touched (`gen/finance/v1/tqm_sample_*`, `gen/openapi/finance/v1/tqm_sample_*`, `src/types/generated/finance/v1/tqm_sample_*`), then `git restore` everything else under `gen/` and `src/types/generated/`. Never hand-edit generated code.
- Proto: run `buf format -w && buf lint && make breaking` before every proto commit. Only additive changes are allowed (new fields or numbers, looser validation).
- Names: tables `tqm_sample_*`, Go packages `tqmsample*`, permissions `finance.tqmsample.<entity>.<action>` (already seeded; **no new IAM migration in this phase**).
- Money and weight: `NUMERIC(18,6)` in DB, `decimal.Decimal` in Go, `string` in proto. No float anywhere, including the frontend: keep strings and never `parseFloat` money.
- Document numbers are made only by the system, in the same tx as the status change (TQ-03), and backed by a unique constraint. Every status change goes through the domain transition function, writes a `tqm_sample_request_history` row and emits an audit entry through `costauditlog.Emitter` (entity type `TQM_SAMPLE_REQUEST`).
- Oracle: SELECT only, using the five `ORACLE_*` vars from `goapps-backend/services/finance/.env.local`. Load just those five lines, because line 12 is malformed. Never print them.
- Migrations: finance **000614** (Q010) and **000615** (Q012); IAM none. Recheck against `origin/main` right before merge. Each migration needs up + down, must be idempotent and must pass `make migration-lint`. Round-trip it only on testcontainers or a scratch DB, never the shared dev DB without asking.
- Backend done = `goapps-backend/CLAUDE.md` §14 pre-flight (`go build`, `go vet`, `go test -race -count=1 ./...`, `goimports`, manual Pattern 1–7 review). Frontend done = `npx tsc --noEmit && npm run lint && npx vitest run <new test files>`.
- No CPR table changes, no ppc calls, no new service or infra.

## Decisions taken in this plan (flip any before execution)
1. **Self-approval is forbidden.** An APPROVER cannot approve or reject a request they own. Separation of duties; the legacy system let anyone approve (L4). **Amended (owner, 2026-12-01):** `SUPER_ADMIN` is exempt and may approve/reject own requests, in production too (see DECISIONS TQ-04).
2. **Visibility (owner, 2026-11-20):** every user with `finance.tqmsample.request.view` sees **all** requests, requester included. There is no row-level read filter. Writes still follow the transition table: a requester acts only on own requests, and an officer acts on all.
3. **Lookup-backed detail fields are validated** against active lookup values when non-empty (sample_form, polymer, luster, cross_section, fastness, end_use, matching, light_source, send_reason, currency). `priority` and base color code stay free text (K10).
4. **`total_invoice` is server-computed** as Σ(qty × price), rounded to the currency's `decimal_places`. Client input is ignored. Check against a legacy Sample Advice printout during UAT.
5. **`tqm_sample_attachment` is deferred.** The proto has no attachment RPC, so a table now would be dead code. It comes with the attachment RPC (phase 2, alongside lab-result photos).
6. **The TQM menus stay visible.** The branch is unpushed and the pages land in Q014/Q015 before any merge, so a hide/unhide migration pair would be churn.

## Review Focus
1. **Two actors on one request at once** (approver approves while the owner cancels or revises). Exactly one wins; the other gets `FailedPrecondition`. Rows are locked with `SELECT … FOR UPDATE` inside the transition tx. Test owned by Q012.
2. **Revise → resubmit** keeps the same `request_no`, does not consume a counter value, stores the rev-N snapshot, and starts the new revision with `approver` cleared. Test owned by Q012.
3. **K1 source abuse:** a source that is SAMPLE, a COLOR that is DRAFT/CANCELLED/REJECTED, a source that does not exist, a COLOR request with a source, or a parent of another type. All give `InvalidArgument` (`NotFound` for a missing id). Test owned by Q012.
4. **Money edge cases:** currency `JPY` (0 decimals) rounding of `total_invoice`, unknown or inactive currency → `InvalidArgument`, empty currency → stored `USD`, 200 items × 12-digit values never overflow `NUMERIC(18,6)`. Test owned by Q012.
5. **Excel import of ~4,346 colors** finishes inside the 30 s request timeout and is all-or-nothing per file. Duplicate rows inside one file, an unknown or inactive base color, or a base past seq 999 produce per-row errors, not a 500. Test owned by Q010.

---

### Task 1 (Q010): Master data schema + backend CRUD + Excel import/export
**Model:** sonnet (four near-identical CRUD sets following the shade/uom pattern; the only rule is the color-code sequence)

**Files:**
- Proto: `goapps-shared-proto/finance/v1/tqm_sample_master.proto`: add `int32 decimal_places = 7;` to `TqmSampleLookup` (output only; set by the Q011 import, 0 for non-currency) → gen.
- Create: `services/finance/migrations/postgres/000614_create_tqm_sample_master.{up,down}.sql`, `migrations_tqm_sample_master_614_test.go`
- Create: `internal/domain/tqmsamplemaster/{lookup.go,basecolor.go,color.go,supplier.go,repository.go,errors.go}` + `color_test.go`, `lookup_test.go`
- Create: `internal/application/tqmsamplemaster/{lookup_handlers.go,basecolor_handlers.go,color_handlers.go,supplier_handlers.go,excel.go}` + `color_import_test.go`
- Create: `internal/infrastructure/postgres/tqm_sample_master_repository.go` (+ `tqm_sample_color_repository.go` if it goes past 400 lines), `tqm_sample_master_repository_integration_test.go`
- Modify: `internal/delivery/grpc/tqm_sample_master_handler.go` (replace the stubs), `cmd/server/main.go` (wiring), `internal/delivery/httpdelivery/gateway.go` (register `TqmSampleMasterService` **and** `TqmSampleRequestService` handlers, closing the backlog item about HTTP routes)

**Schema (000614):**
- `tqm_sample_lookup(lookup_id BIGSERIAL PK, category VARCHAR(30), code VARCHAR(30), name VARCHAR(100), sort_order INT DEFAULT 0, decimal_places SMALLINT NULL, is_active BOOL DEFAULT TRUE, audit cols)`, `UNIQUE(category, code)`, `CHECK category IN ('SAMPLE_FORM','POLYMER','LUSTER','CROSS_SECTION','FASTNESS','END_USE','MATCHING','LIGHT_SOURCE','SEND_SUBJECT','FB_STATUS','COMMERCIAL_STATUS','COURIER','SEND_REASON','CURRENCY')`, `CHECK (category = 'CURRENCY') = (decimal_places IS NOT NULL)`, `CHECK decimal_places BETWEEN 0 AND 6`. Seed `('CURRENCY','USD','US Dollar',decimal_places 2)` `ON CONFLICT DO NOTHING` so the default currency exists before Q011.
- `tqm_sample_base_color(base_color_id BIGSERIAL PK, code VARCHAR(20) UNIQUE, name VARCHAR(100), last_seq INT NOT NULL DEFAULT 0 CHECK (last_seq BETWEEN 0 AND 999), is_active, audit)`.
- `tqm_sample_color(color_id BIGSERIAL PK, base_color_id BIGINT NOT NULL REFERENCES tqm_sample_base_color, color_code VARCHAR(30) UNIQUE, name VARCHAR(100), is_active, audit)`.
- `tqm_sample_supplier(supplier_id BIGSERIAL PK, code VARCHAR(30) UNIQUE, name VARCHAR(200), is_internal BOOL DEFAULT FALSE, is_active, audit)`.
- Down drops all four in reverse FK order.

**Interfaces — Produces:**
- `tqmsamplemaster.Category` (string type) + `func ParseCategory(s string) (Category, error)`.
- `func FormatColorCode(baseCode string, seq int) (string, error)` returns `baseCode + fmt.Sprintf("%03d", seq)`, or `ErrColorSeqExhausted` when seq < 1 or seq > 999.
- `LookupRepository.GetActive(ctx, c Category, code string) (*Lookup, error)` returns `ErrLookupNotFound` for missing or inactive. **Q012 depends on this.**
- `ColorRepository.CreateNext(ctx, baseColorID int64, name, actor string) (*Color, error)` runs in one tx: `UPDATE tqm_sample_base_color SET last_seq = last_seq + 1 WHERE base_color_id=$1 AND is_active RETURNING code, last_seq`, then `FormatColorCode`, then insert. That makes it concurrency-safe without MAX()+1 (L4).
- `ColorRepository.UpsertLegacy(ctx, baseColorID int64, code, name string, active bool) (UpsertOutcome, error)` keeps the legacy code verbatim and sets `last_seq = GREATEST(last_seq, <seq parsed from code>)` when the code matches `^<base>\d{3}$`. **Q011 depends on this.**
- `BaseColorRepository.UpsertByCode`, `SupplierRepository.UpsertByCode`, `LookupRepository.UpsertByCode(ctx, Lookup) (UpsertOutcome, error)` for Q011. Reuse `customer.UpsertOutcome` semantics (copy the enum; don't import across domains).
- Color Excel import: a row with an empty `color_code` → `CreateNext`. A row with an existing `color_code` → update the name per `duplicate_action`. A row with an unknown `color_code` → row error ("color_code is generated; leave empty"). The whole file runs in one tx; any row error with `duplicate_action=error` rolls back.

- [ ] **Step 1: Failing tests.**
  - `TestFormatColorCode`: `("1",1)→"1001"`, `("1",42)→"1042"`, `("RED",999)→"RED999"`, `("1",1000)→ErrColorSeqExhausted`, `("1",0)→ErrColorSeqExhausted`.
  - `TestParseCategory`: `"CURRENCY"` ok, `"currency"` → error, `""` → error.
  - Migration 614 round-trip (pattern `migrations_tqm_sample_doc_counter_612_test.go`): up → USD lookup exists with decimal_places 2; a `POLYMER` lookup with decimal_places 2 fails CHECK; base `last_seq=1000` fails CHECK; down → the 4 tables are gone; up again OK.
  - Repo integration `TestTqmSampleColor_CreateNextConcurrent`: 20 goroutines `CreateNext` on base "1" → codes `1001…1020`, all unique, `last_seq=20`.
  - Repo integration `TestTqmSampleColor_UpsertLegacyBumpsSeq`: upsert `"1057"` then `CreateNext` → `"1058"`; upsert `"1X"` (non-matching) leaves `last_seq` unchanged.
  - **(Review Focus 5)** `TestTqmSampleColorImport_Bulk`: generate an xlsx with 4,346 rows over 10 bases + 2 duplicate rows + 1 row on an inactive base → completes in < 30 s; `success_count=4346`, 3 row errors, no 500. With `duplicate_action=error` the same file → 0 rows persisted.
- [ ] **Step 2:** `go test ./internal/domain/tqmsamplemaster/...` and `INTEGRATION_TEST=true go test ./migrations/postgres ./internal/infrastructure/postgres ./internal/application/tqmsamplemaster -run 'TqmSample(Master|Color)' -v` → FAIL.
- [ ] **Step 3:** Proto field + gen (drift rule). Then migration, domain, repos, application handlers (Export/Import/Template via `services/shared/excel`), delivery, wiring, gateway registration.
- [ ] **Step 4:** Tests PASS. Start finance from the worktree (`dev.sh`) and run `curl -H "Authorization: Bearer <admin token>" localhost:8090/api/v1/finance/tqm-sample/lookups?page=1&page_size=10` → 200 with the USD row (finance HTTP is on 8090 locally). Paste the response into the task report.
- [ ] **Step 5:** Pre-flight. Commit `[Q010] tqm sample master data CRUD + excel` (proto repo: proto; backend: code + migration + touched gen; frontend: touched gen). Docs: ACCEPTANCE 1.1 (partial: "schema + CRUD"), uncommitted.

### Task 2 (Q011): CLI `import-tqm-sample-master` + lookup proposal CSV
**Model:** sonnet (port of the `cmd/sync-mb-active` shape; the only judgment call is free-text normalization)

**Files:**
- Create: `services/finance/cmd/import-tqm-sample-master/{main.go,flags.go,oracle.go,apply.go,proposal.go,proposal_test.go,README.md}`, mirroring `cmd/sync-mb-active`'s split.
- Create: `services/finance/internal/infrastructure/oracle/tqm_sample_master_source.go`. Its SELECTs cover `MGTDAT.MGT_CDM_COLOR_MASTER`, `MGT_CDM_BASE_COLOR`, `MGT_CDM_SUPPLIER`, `MGT_CDM_FB_STATUS`, `MGT_CDM_FB_COMMERCIALIZED`, and `SELECT CURR_CODE, CURR_DECIMAL FROM MGTDAT.FM_CURRENCY`.

**Interfaces:**
- Consumes: the Task 1 `UpsertLegacy` / `UpsertByCode` methods.
- Flags: `--apply` (default off = dry-run report only), `--proposal-csv <path>` (write proposal), `--load-mapping <approved.csv>` (load the TQM-approved mapping into `tqm_sample_lookup`; refuses rows whose `approved` column ≠ `Y`).
- Proposal CSV columns: `source_table,source_column,raw_value,usage_count,proposed_category,proposed_code,proposed_name,approved`. Free-text sources: `MGT_CDM.CDM_MGT_TYPE`→SAMPLE_FORM, the customer and MGT polymer/luster/cross-section/fastness/end-use/matching/light-source columns of `MGT_CDM`→their categories, `MGT_CDM_SEND_TO_MARKETING.CDMM_SUBJECT`→SEND_SUBJECT, `MGT_SMA_HEAD` send-reason→SEND_REASON, the courier column in `MGT_CDM_SEND_TO_DES`→COURIER. Get exact column names in Step 1.
- `func ProposeCode(raw string) string` makes the code UPPER, maps runs of non-alphanumerics to `_`, and trims `_`. `func groupKey(raw string) string` = `ProposeCode` with all `_` removed, then a trailing `S` dropped after a letter, so `Pom-Pom`/`POM-POM`/`POMPOM` and `STRIP`/`STRIPS`/`2 STRIP(S)`/`2 Strips` collapse (L6). Rows sharing a `groupKey` get the same `proposed_code` (the most-used spelling).

- [ ] **Step 1:** List the real column names with `SELECT table_name, column_name FROM all_tab_columns WHERE owner='MGTDAT' AND table_name IN (…)` (read-only) and record them in the CLI README.
- [ ] **Step 2: Failing tests** (`proposal_test.go`): `ProposeCode("Pom-Pom")=="POM_POM"`; `groupKey("POMPOM")==groupKey("Pom-Pom")=="POMPOM"`; `groupKey("STRIPS")==groupKey("Strip")`; `groupKey("2 STRIP(S)")==groupKey("2 Strips")=="2STRIP"`; the merged row gets the higher-usage spelling as `proposed_name`; empty or whitespace raw values are dropped.
- [ ] **Step 3:** Run `go test ./cmd/import-tqm-sample-master/...` → FAIL. Implement. → PASS.
- [ ] **Step 4:** Dry-run against a scratch DB (env loads only the 5 `ORACLE_*` vars), then `--apply`. Verify with SQL: `count(tqm_sample_color)` = Oracle `count(*) FROM MGTDAT.MGT_CDM_COLOR_MASTER` (±4,346), and likewise for base color, supplier, FB status, commercialized and currency. Rerun `--apply` → 0 inserted / 0 updated (idempotent). Report legacy color codes that did not match `^<base>\d{3}$`.
- [ ] **Step 5:** `--proposal-csv tqm-lookup-proposal-2026-11-20.csv` → hand it to the owner for TQM review. **Stop here and report.** The task stays `WIP(menunggu persetujuan CSV TQM)`. Q012 onward do not wait for it.
- [ ] **Step 6 (after TQM approves, whenever that is):** `--load-mapping approved.csv --apply` on the scratch DB → lookup counts match the approved rows. Docs: ACCEPTANCE 1.1 fully closed, Q011 → ARCHIVE.
- [ ] **Step 7:** Pre-flight; commit `[Q011] import-tqm-sample-master CLI + lookup proposal`. Commit the CSV only to `docs-markdown/goapps/tqm/` (never to the backend), and only with the owner's OK.

**── Batch review R1 (Q010 + Q011), sonnet reviewer.** Focus: color sequence concurrency, import atomicity, the Oracle SELECT-only guarantee, migration down order.

### Task 3 (Q012): Development Request domain, schema, state machine, numbering
**Model:** opus (state machine + concurrent numbering + revise snapshots; mistakes here are expensive to undo)

**Files:**
- Proto `tqm_sample_request.proto`:
  - `customer_code` `max_len` 30→50 in Create/Update/List (backlog).
  - Add `int64 parent_id = 3 [(buf.validate.field).int64.gte = 0];` and `int64 source_request_id = 4 [(buf.validate.field).int64.gte = 0];` to `CreateTqmSampleRequestRequest`. Both are immutable after create.
  - Then gen.
- Create: `migrations/postgres/000615_create_tqm_sample_request.{up,down}.sql`, `migrations_tqm_sample_request_615_test.go`
- Create: `internal/domain/tqmsample/{request.go,status.go,transition.go,number.go,detail.go,repository.go,errors.go}` + `transition_test.go`, `number_test.go`, `request_test.go`
- Create: `internal/application/tqmsample/{create.go,update.go,get_list.go,transition.go,duplicate.go,history.go,validate.go}` + `validate_test.go`
- Create: `internal/infrastructure/postgres/{tqm_sample_request_repository.go,tqm_sample_request_detail.go,tqm_sample_doc_counter.go}` + `tqm_sample_request_integration_test.go`
- Modify: `internal/delivery/grpc/tqm_sample_request_handler.go` (all RPCs **except** Approve/Reject, which stay Unimplemented until Q013); `cmd/server/main.go`; `internal/delivery/grpc/tqm_sample_permission_map_test.go`

**Schema (000615):**
- `tqm_sample_request`: `request_id BIGSERIAL PK`, `type VARCHAR(10) CHECK IN ('COLOR','SAMPLE')`, `request_no VARCHAR(30) NULL UNIQUE`, `status VARCHAR(20) CHECK IN (all 11 enum names minus UNSPECIFIED)`, `revision INT DEFAULT 0`, `customer_code VARCHAR(50) NULL`, `customer_name VARCHAR(200) NOT NULL`, `is_prospect BOOL`, `parent_id BIGINT NULL REFERENCES tqm_sample_request`, `source_request_id BIGINT NULL REFERENCES tqm_sample_request`, `source_variant_id BIGINT NULL` (no FK until phase 2), `requester_user_id VARCHAR(64)`, `requester_name`, `approver_user_id NULL`, `approver_name NULL`, `submitted_at NULL`, `decided_at NULL`, audit cols, `CHECK (source_request_id IS NULL OR type='SAMPLE')`, `CHECK (is_prospect = (customer_code IS NULL))`, index `(status, type)` + `(requester_user_id)`.
- `tqm_sample_request_color` (1:1, PK = FK `request_id`): the 27 `TqmSampleColorDetail` fields, `shade_id BIGINT NULL REFERENCES cost_erp_shade`.
- `tqm_sample_request_advice` (1:1): the advice header fields; money `NUMERIC(18,6)`; `currency_code VARCHAR(10) NOT NULL DEFAULT 'USD'`; `total_invoice NUMERIC(18,6)`.
- `tqm_sample_advice_item`: `item_id BIGSERIAL`, `request_id FK ON DELETE CASCADE`, `line_no`, item fields, `qty/price/net_weight_kg NUMERIC(18,6)`, the 16 K7 property columns `VARCHAR(50)`, `UNIQUE(request_id, line_no)`.
- `tqm_sample_request_history`: `history_id`, `request_id`, `action VARCHAR(20)`, `from_status`, `to_status`, `revision`, `actor_user_id`, `actor_name`, `note`, `snapshot JSONB NULL`, `created_at`. Index `(request_id, created_at)`.

**Transition table** (`func Transition(a Action, from Status, actor Actor, ownerUserID string) (Status, error)`, pure, no I/O). `actor.IsSuperAdmin` passes every role check and, since the 2026-12-01 amendment to Decision 1, also the self-approval rule.

| Action | From | To | Allowed actor |
|---|---|---|---|
| submit | DRAFT | SUBMITTED | owner with REQUESTER, or OFFICER |
| approve | SUBMITTED | APPROVED | APPROVER, not owner |
| reject | SUBMITTED | REJECTED (reason required) | APPROVER, not owner |
| revise | SUBMITTED, APPROVED, REJECTED | DRAFT, revision+1, snapshot | owner with REQUESTER, or OFFICER |
| cancel | DRAFT, SUBMITTED, APPROVED, REJECTED | CANCELLED (reason required) | owner with REQUESTER, or OFFICER |
| update (no status change) | DRAFT | DRAFT | owner with REQUESTER, or OFFICER |

Every other (action, from) pair → `ErrInvalidTransition` (→ `FailedPrecondition`); a wrong actor → `ErrForbidden` (→ `PermissionDenied`). Duplicate is not a transition: any status, actor needs REQUESTER or OFFICER, produces a new DRAFT (no number, revision 0, parent/source cleared, items copied).

**Interfaces — Produces** (Q013 and Q015 rely on these):
- `tqmsample.Actor{UserID, Name string; Roles []string}` with `Has(role string) bool`, `IsSuperAdmin() bool`.
- `func DocKind(t Type) string` (COLOR→`MGT_PD`, SAMPLE→`SMA`), `func FormatRequestNo(t Type, seq, year int) string` → `MGT-PD-007/2026`, `SMA-1000/2026` (`%03d`, grows past 999).
- `Repository.InTx(ctx, func(tx TxRepository) error) error`; `TxRepository.GetForUpdate(ctx, id) (*Request, error)`, `NextNo(ctx, kind string, year int) (int, error)` (the TQ-03 `INSERT … ON CONFLICT (doc_kind, period_key) DO UPDATE SET last_no = tqm_sample_doc_counter.last_no + 1, updated_at = NOW() RETURNING last_no`), `Save(ctx, *Request) error`, `AddHistory(ctx, HistoryEntry) error`.
- `application/tqmsample.TransitionHandler.Handle(ctx, TransitionCommand{RequestID int64; Action tqmsample.Action; Actor tqmsample.Actor; Note string}) (*tqmsample.Request, error)`. In one tx it runs `GetForUpdate` → `Transition` → (submit and `request_no` empty → `NextNo` + format, year = `Clock()` in `Asia/Jakarta`) → (revise → history row with `snapshot` = JSON of the full request at the old revision, then `revision++`, clear approver) → `Save` → `AddHistory`. It emits the audit entry (`OpStatusChange`) after commit. `Clock func() time.Time` is a field so tests can inject a time.
- `Notifier` interface hook on `TransitionHandler` (nil-safe; Q013 sets it): `Notify(ctx, req *tqmsample.Request, a tqmsample.Action, actor tqmsample.Actor)`.
- Validation (`validate.go`):
  - Customer: `customer_code` non-empty → `customer.Repository.GetByCode`, must be active, and `customer_name` is overwritten with the master name. Empty → prospect, name required.
  - Shade: when `shade_id` is set, the shade must exist.
  - Lookup-backed fields go through `LookupRepository.GetActive` (Decision 3).
  - Currency: empty → `USD`; must be an active CURRENCY lookup.
  - `total_invoice` per Decision 4.
  - K1: `source_request_id` is only allowed on SAMPLE, and the source must exist, be of type COLOR, and in status APPROVED (phase 2 tightens this to "variant OK"). `source_variant_id` must be 0 in this phase.
  - `parent_id`: must exist and have the same type.
- List: clamp `pagination.page` to ≥ 1 and `page_size` to 1..100 (default 20) in the delivery handler (backlog). No per-user read filter (Decision 2).

- [ ] **Step 1: Failing unit tests.**
  - `TestTransition_Table`: table-driven over **every** (action × from-status × actor) combination, with actors {owner-requester, other-requester, officer, approver, approver-who-is-owner, super-admin, super-admin-who-is-owner}. Assert exactly the table above; spot asserts: approver-who-is-owner approve → `ErrForbidden`; other-requester submit → `ErrForbidden`; approve from DRAFT → `ErrInvalidTransition`; cancel from CANCELLED → `ErrInvalidTransition`.
  - `TestFormatRequestNo`: `(COLOR,7,2026)→"MGT-PD-007/2026"`, `(SAMPLE,1000,2026)→"SMA-1000/2026"`.
  - **(Review Focus 4)** `TestTotalInvoice`: items `[qty "3", price "1.333333"]` in USD → `"4.00"`; same in `JPY` (0 decimals) → `"4"`; 200 items of qty `999999999999` × price `0.000001` → no overflow, exact.
- [ ] **Step 2: Failing integration tests** (`INTEGRATION_TEST=true`, pgcontainer):
  - Migration 615 round-trip: 614→615→614→615. Asserts: `source_request_id` on a COLOR row fails CHECK; a duplicate `request_no` fails UNIQUE.
  - `TestTqmSampleNumbering_Concurrent`: 50 DRAFTs (25 COLOR, 25 SAMPLE), 50 goroutines submit → `MGT-PD-001…025/2026` and `SMA-001…025/2026`, no gaps, no duplicates. Plus: a submit whose tx fails after `NextNo` (forced via an invalid detail) does not consume a number. Plus: `Clock` = 2026-12-31 23:30 UTC (=2027-01-01 WIB) → number `/2027`, counter `period_key=2027`.
  - **(Review Focus 1)** `TestTqmSampleTransition_Race`: a SUBMITTED request; approver approve and owner cancel run concurrently → exactly one succeeds, the other gets `ErrInvalidTransition`; history has exactly one new row.
  - **(Review Focus 2)** `TestTqmSampleRevise_KeepsNumber`: submit → approve (set status directly through the domain in the test; the approve RPC comes in Q013) → revise → history has a snapshot whose `revision=0` and `status=APPROVED`; request is `revision=1`, `DRAFT`, approver empty → resubmit → same `request_no`, counter `last_no` unchanged.
  - **(Review Focus 3)** `TestTqmSampleCreate_SourceRules`: SAMPLE with source = SAMPLE → InvalidArgument; source = DRAFT COLOR → InvalidArgument; source = CANCELLED COLOR → InvalidArgument; COLOR with a source → InvalidArgument; nonexistent source id → NotFound; requester B with a source = A's APPROVED COLOR → OK; SAMPLE with parent = COLOR → InvalidArgument.
  - `TestTqmSampleCreate_Customer`: code `C001` active → `customer_name` = master name even if the client sent another; inactive code → InvalidArgument; empty code + name → `is_prospect=true`; 50-char code accepted.
  - `TestTqmSampleList_Visibility`: requester A sees B's requests in List and Get, but Update/Submit/Cancel on B's request → PermissionDenied; `page_size=1000` → 100 rows max.
- [ ] **Step 3:** Strengthen `tqm_sample_permission_map_test.go` (backlog). For every TqmSample method, assert the action segment equals the expected value from a verb table: `List|Get|Download→view`, `Create→create`, `Update→update`, `Deactivate→delete`, `Export→export`, `Import→import`, `Submit|Approve|Reject|Revise|Cancel|Duplicate→<verb lowercased>`, `ListTqmSampleRequestHistory→view`. Assert the entity segment from the method name (`Lookup→lookup`, `BaseColor→basecolor`, `Color→color`, `Supplier→supplier`, `Request→request`).
- [ ] **Step 4:** Run the above → FAIL. Implement proto + gen, migration, domain, repo, application, delivery. → PASS.
- [ ] **Step 5:** `make migrate-up && make migrate-down && make migrate-up` on a scratch DB in `goapps-v2-postgres` (not the shared DB). Pre-flight. Commit `[Q012] tqm sample request domain, state machine, numbering` (proto, backend, frontend gen). Docs: ACCEPTANCE 1.2 + 1.3, uncommitted.

### Task 4 (Q013): Head of TQM approval + notifications + IAM test harness
**Model:** sonnet (wires two RPCs onto the Q012 transition handler; the logic already exists)

**Files:**
- Modify: `internal/delivery/grpc/tqm_sample_request_handler.go` (Approve, Reject → `TransitionHandler`)
- Create: `internal/infrastructure/iamnotifier/tqm_sample_notifier.go` + `_test.go` (pattern `mbhead_notifier.go`), wired in `cmd/server/main.go` as `TransitionHandler.Notifier`
- Create: `internal/delivery/grpc/tqm_sample_request_handler_test.go`
- Modify: `services/iam/migrations/postgres/migrations_tqm_sample_102_test.go`: drop `TQM_TEST_ADMIN_DSN`; build the admin DSN from the standard `TEST_DB_HOST/PORT/USER/PASSWORD` env with the same defaults as `internal/infrastructure/postgres/test_helpers_test.go` (localhost:5435 iam/iam123, db `postgres`); gate only on `INTEGRATION_TEST=true` (backlog).

**Interfaces:**
- Consumes: `TransitionHandler`, `Notifier` and `Actor` from Task 3; `iamclient.NotificationClient.RequestNotification`.
- Produces: event types `TQM_SAMPLE_APPROVED`, `TQM_SAMPLE_REJECTED`, sent with rule `BY_USER_ID = requester_user_id`, `SourceService "finance"`, `SourceType "tqm_sample_request"`, payload `{"path":"/tqm/sample/requests/<id>"}`, `IdempotencyKey "<event>:<id>:<revision>"` (revision included so a re-approval after revise notifies again). Notification is best-effort after commit: errors are logged and never returned.

- [ ] **Step 1: Failing tests.**
  - Handler test with a fake repo: approver ctx approves a SUBMITTED request → status APPROVED, `approver_user_id` set, one history row `action=approve`, one audit entry `STATUS_CHANGE`, notifier called once with `TQM_SAMPLE_APPROVED`. Reject with empty reason → InvalidArgument (protovalidate); with a reason → REJECTED, note = reason.
  - Approve → revise → resubmit → approve again → succeeds; the notifier gets two distinct idempotency keys (`…:0`, `…:1`).
  - `PermissionInterceptor` with ctx perms = `request.view,request.submit` (no approve) on `/finance.v1.TqmSampleRequestService/ApproveTqmSampleRequest` → `codes.PermissionDenied`.
  - Approver who owns the request → `PermissionDenied` (domain, Decision 1).
  - Notifier returns an error → the RPC still succeeds and the status is committed.
- [ ] **Step 2:** `go test ./internal/delivery/grpc ./internal/infrastructure/iamnotifier -run TqmSample -v` → FAIL. Implement. → PASS.
- [ ] **Step 3:** `INTEGRATION_TEST=true go test ./migrations/postgres -run TqmSample102 -v` in `services/iam`, with only the standard `TEST_DB_*` env (local iam postgres) → PASS, no extra env.
- [ ] **Step 4:** Pre-flight (finance + iam). Commit `[Q013] tqm sample approve/reject + notifications`. Docs: ACCEPTANCE 1.4, uncommitted.

**── Batch review R2 (Q012 + Q013), opus reviewer.** Focus: the transition table vs PRD §4/§6, the lock + counter in one tx, revise snapshot completeness, K1 validation, decimal rounding, a requester writing to another user's request.

### Task 5 (Q014): Frontend master data (TQM + finance customer)
**Model:** sonnet (pattern copy of the shade/uom pages)

**Files:**
- Modify: `src/lib/grpc/clients.ts` (`getTqmSampleMasterClient`, `getTqmSampleRequestClient`, `getCustomerClient`)
- Create BFF: `src/app/api/v1/finance/tqm-sample/{lookups,base-colors,colors,suppliers}/route.ts`, `[id]/route.ts`, `export/`, `import/`, `template/` (pattern `src/app/api/v1/finance/uoms/**`); `src/app/api/v1/finance/customers/{route.ts,[customerId]/route.ts,sync/route.ts}` (pattern `shades/**`)
- Create: `src/types/finance/tqm-sample-master.ts`, `src/types/finance/customer.ts` (normalizers, camel/snake tolerant)
- Create: `src/hooks/finance/use-tqm-sample-master.ts`, `src/hooks/finance/use-customer.ts`
- Create: `src/components/tqm/sample/master/{lookup-tab.tsx,base-color-tab.tsx,color-tab.tsx,supplier-tab.tsx,index.ts}` (reuse `components/shared/data-table`, `form-dialog`, the import dialog pattern from `components/finance/uom/uom-import-dialog.tsx`)
- Create: `src/app/(dashboard)/tqm/sample/master/{page.tsx,master-page-client.tsx,loading.tsx}` (tabs: Lookup | Base Color | Color | Supplier; lookup tab has a category filter); `src/app/(dashboard)/finance/master/customers/{page.tsx,customers-page-client.tsx,loading.tsx}` (list, MANUAL create/edit, deactivate, Sync button gated by `finance.master.customer.sync`)
- Create: `src/components/finance/customer/customer-combobox.tsx` (search active customers + "prospect" free-text option). **Q015 depends on it.**
- Test: `src/types/finance/__tests__/tqm-sample-master.test.ts`

**Interfaces — Produces:** `useTqmSampleLookups({category, activeOnly})` returns `TqmSampleLookup[]` (used by Q015 selects); `<CustomerCombobox value onChange />` where value = `{customerCode: string | null, customerName: string}`.

- [ ] **Step 1: Failing test:** normalizer maps `{lookup_id:"5", decimal_places:2, is_active:true}` and the camelCase form to the same object; `color_code` is never sent in a create payload built by `toCreateColorPayload`.
- [ ] **Step 2:** `npx vitest run src/types/finance/__tests__/tqm-sample-master.test.ts` → FAIL. Implement. → PASS.
- [ ] **Step 3:** In the dev stack (`dev.sh`), as a `TQM_SAMPLE_ADMIN` user: create a base color, add 2 colors (codes `<base>001`, `<base>002` appear), export, re-import the export with `update`, and see the supplier CRUD work. As an admin, open the customer page and run Sync. Record the screens and steps in the task report.
- [ ] **Step 4:** `npx tsc --noEmit && npm run lint`. Commit `[Q014] frontend tqm sample master + finance customer`.

### Task 6 (Q015): Frontend Development Request
**Model:** sonnet (forms + list + detail; the rules live in the backend)

**Files:**
- Create BFF: `src/app/api/v1/finance/tqm-sample/requests/{route.ts,[requestId]/route.ts,[requestId]/{submit,approve,reject,revise,cancel,duplicate,history}/route.ts}`
- Create: `src/types/finance/tqm-sample-request.ts` (normalizer; status/type enum ↔ label; money stays string), `src/hooks/finance/use-tqm-sample-request.ts`
- Create: `src/lib/tqm/request-actions.ts`: `availableActions(req, me: {userId, permissions, roles}) : Action[]`, a mirror of the Q012 transition table for button visibility only (the backend is the authority).
- Create: `src/components/tqm/sample/request/{request-filters.tsx,request-table.tsx,color-form.tsx,advice-form.tsx,advice-items-editor.tsx,status-timeline.tsx,action-bar.tsx,reason-dialog.tsx}`
- Create: `src/app/(dashboard)/tqm/sample/requests/{page.tsx,requests-page-client.tsx,loading.tsx}`, `new/page.tsx` (`?type=COLOR|SAMPLE&source=<id>` prefills a SAMPLE from a COLOR: customer, product, shade, `source_request_id`), `[requestId]/page.tsx` (detail + timeline + action bar + "Buat SAMPLE dari COLOR", shown on APPROVED COLOR only)
- Test: `src/lib/tqm/__tests__/request-actions.test.ts`

**Form specifics:** COLOR form puts customer vs MGT spec side by side (two columns per property, legacy TQMCDM04), with lookup selects from `useTqmSampleLookups` and priority as free text. SAMPLE form has the advice header, currency select (default USD, from the CURRENCY lookup) and an items editor (≤ 200 rows) with a collapsible K7 property section per item. `total_invoice` is read-only, shown from the server response. Customer uses `CustomerCombobox`. Shade uses the existing `components/finance/shade/shade-combobox.tsx` plus free-text code/name fallback (TQ-05).

- [ ] **Step 1: Failing test** `request-actions.test.ts`: owner-requester on DRAFT → `[update, submit, cancel, duplicate]`; approver on SUBMITTED not owner → `[approve, reject]`; approver who is owner on SUBMITTED → excludes approve/reject; officer on APPROVED → `[revise, cancel, duplicate]`; anyone on CANCELLED → `[duplicate]` only if they can create.
- [ ] **Step 2:** `npx vitest run src/lib/tqm/__tests__/request-actions.test.ts` → FAIL. Implement. → PASS.
- [ ] **Step 3:** Browser walk-through in the dev stack with 3 users (REQUESTER, OFFICER, APPROVER): COLOR draft → submit (number `MGT-PD-NNN/2026` appears) → approver rejects with reason → requester revises (rev 1, timeline shows the snapshot entry) → submit → approve. Then "Buat SAMPLE dari COLOR" → SAMPLE with 2 items in IDR → submit (`SMA-NNN/2026`). Requester B sees A's requests but gets no edit/submit/cancel/revise buttons on them. Record the steps in the task report (ACCEPTANCE 1.5 needs the owner/TQM demo itself).
- [ ] **Step 4:** `npx tsc --noEmit && npm run lint`. Commit `[Q015] frontend tqm sample development request`. Docs: ACCEPTANCE 1.5 "siap demo", uncommitted.

**── Batch review R3 (Q014 + Q015), sonnet reviewer.** Focus: no float on money, BFF auth passthrough, action visibility vs backend table, a11y of forms (labels, keyboard on comboboxes).

**── Final whole-branch review, opus.** Across all three worktrees `main..feat/tqm` (Phase 0 + Phase 1, since the Phase 0 final review was deferred).

---

**Order:** Q010 → Q011 (Steps 1–5; then wait for the CSV) → R1 → Q012 → Q013 → R2 → Q014 → Q015 → R3 → final review. Q011 Step 6 runs whenever TQM approves and blocks only ACCEPTANCE 1.1.
**Execution:** subagent-driven, one implementer per task at the model listed, **no per-task review**, batched reviews R1–R3 + final opus. **Stop and report to the owner after every task.**
**Gate note:** ACCEPTANCE says phase 1 should not *start* before G0 is closed; 0.1 (push) and 0.2 (CI) are still open. The owner decides whether that blocks Q010.
