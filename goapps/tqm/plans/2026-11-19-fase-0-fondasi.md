# TQM Fase 0 (Fondasi) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close gate G0 (ACCEPTANCE 0.1–0.5): branches, proto contract, `tqmsample` module skeleton in finance + doc counter, IAM roles/menus/permissions, finance customer master synced from Oracle.

**Architecture:** TQM is a module inside `services/finance` (TQ-01), contract-first via `goapps-shared-proto/finance/v1/tqm_sample_*.proto`. Phase 0 ships only scaffolding + one table (counter) + customer master; no business logic (that is Q012+).

**Tech Stack:** Go 1.26, Postgres 18, golang-migrate, buf, gRPC, Oracle (read-only, MGTDAT).

**Spec:** `docs-markdown/goapps/tqm/` — CONTEXT.md, DECISIONS.md (TQ-01..07), PRD.md §3a/§4/§6/F1–F2, TASKS.md (Q000–Q004).

## Global Constraints
- Branch `feat/tqm` from `main` in backend, frontend, proto. Commits `[Q0xx] ...`, per-path `git add` (never `-A`); no stash/reset/rebase/force-push.
- Names: tables `tqm_sample_*`, Go pkgs `tqmsample*`, roles `TQM_SAMPLE_*`, permissions `finance.tqmsample.<entity>.<action>` (4 lowercase segments, no underscore).
- Never hand-edit `goapps-backend/gen/` or `goapps-frontend/src/types/generated/`.
- Money/weight: `NUMERIC` / `decimal.Decimal` / proto `string`. No float.
- Oracle: SELECT only, account MGTDAT via `ORACLE_USER`/`ORACLE_PASSWORD`.
- No CPR table changes, no calls to ppc, no new service/port/infra.
- Migrations: up + down, idempotent, round-trip tested. Finance next = **000612**, IAM next = **000102**. Re-check against `main` right before merge (shared numbering).
- Done = backend lint pre-flight (`goapps-backend/CLAUDE.md` §14) + `make test` in finance/iam green.

## Review Focus
1. Migration number collision with another team merging to `main` first → rename before merge; round-trip test must still pass.
2. Customer sync run twice / row edited to MANUAL between runs → MANUAL row untouched, second run is a no-op (Q004 test).
3. Oracle row disappears or becomes frozen (`CUST_FRZ_FLAG_NUM=1`) → local row deactivated, never deleted (Q004 test).
4. New IAM action (`revise`) not in `chk_permission_action` → migration fails mid-way; widen the CHECK first in the same file (Q003 test asserts insert succeeds).
5. RPC added to proto but missing from `auth_interceptor.go` method→permission map → callable without permission. Q001 adds a test that every `TqmSample*Service` method has a mapping.

---

### Task 1 (Q000): Branches
**Model:** haiku (git commands only)

- [ ] **Step 1:** In `goapps-backend`, `goapps-frontend`, `goapps-shared-proto`: `git switch main && git pull --ff-only && git switch -c feat/tqm && git push -u origin feat/tqm`.
- [ ] **Step 2:** Verify: `gh api repos/mutugading/<repo>/branches/feat/tqm --jq .name` → `feat/tqm` for all three.
- [ ] **Step 3:** ACCEPTANCE 0.1 Bukti: append "branch `feat/tqm` ada di backend/frontend/proto". Move Q000 to ARCHIVE. `git -C docs-markdown commit goapps/tqm/ -m "[Q000] kickoff branch"`.

### Task 2 (Q002): Proto contract
**Model:** opus (the contract for every phase; changing it later is a breaking change)

**Files:**
- Create: `goapps-shared-proto/finance/v1/tqm_sample_master.proto`, `goapps-shared-proto/finance/v1/tqm_sample_request.proto`
- Generated (do not edit): `goapps-backend/gen/finance/v1/tqm_sample_*`, `goapps-frontend/src/types/generated/finance/v1/tqm_sample_*`

**Interfaces — Produces:**
- `service TqmSampleMasterService`: `ListLookups/GetLookup/CreateLookup/UpdateLookup/DeactivateLookup` (`Lookup{lookup_id, category, code, name, sort_order, is_active}`), same 5-RPC set for `Color` (`color_id`, `base_color_id`, `color_code` server-generated, `name`) and `BaseColor`, and `Supplier` (`supplier_id, code, name, is_internal, is_active`). Plus `Export*/Import*/Download*Template` following the shade/uom pattern.
- `service TqmSampleRequestService`: `CreateRequest, GetRequest, UpdateRequest, ListRequests` (filters: type, status, customer_code, date_from/to, search, pagination via `common.v1`), actions `SubmitRequest, ApproveRequest, RejectRequest(reason required), ReviseRequest, CancelRequest(reason), DuplicateRequest`, `ListRequestHistory`.
- `enum TqmSampleRequestType {UNSPECIFIED, COLOR, SAMPLE}`; `enum TqmSampleRequestStatus` with all §4 states: `DRAFT, SUBMITTED, APPROVED, REJECTED, LAB_TRIAL, RESULT, READY_TO_SEND, DESPATCHED, FEEDBACK, CLOSED, CANCELLED` (fase 2–3 reuse; no breaking change later).
- `DevelopmentRequest`: `request_id, type, request_no (output only), status, revision, customer_code, customer_name, is_prospect, parent_id, source_request_id, source_variant_id, requester, approver, oneof detail { ColorDetail color; AdviceDetail advice }`, audit fields. `AdviceItem` carries K7 technical properties (fields listed in PRD F2.3) and money/weight as `string`. Shade as `shade_id` (optional int64) + `shade_code` + `shade_name` (TQ-05).

- [ ] **Step 1:** Write both files following `goapps-shared-proto/CLAUDE.md` §6–§12, §17 (buf.validate, `google.api.http` under `/api/v1/finance/tqm-sample/...`).
- [ ] **Step 2:** `make lint && make breaking` → both exit 0.
- [ ] **Step 3:** `make gen-all` → `ls ../goapps-backend/gen/finance/v1/ | grep tqm_sample` and the frontend equivalent both non-empty.
- [ ] **Step 4:** Commit proto + gen output in each repo `[Q002] proto tqm_sample master + request`; docs commit (ACCEPTANCE 0.3, ARCHIVE).

### Task 3 (Q001): `tqmsample` module skeleton + doc counter
**Model:** sonnet (scaffolding + one table, following the shade pattern)

**Files:**
- Create: `services/finance/internal/delivery/grpc/tqm_sample_master_handler.go`, `tqm_sample_request_handler.go` (embed `financev1.UnimplementedTqmSample*ServiceServer`; constructor `NewTqmSampleMasterHandler() *TqmSampleMasterHandler`, same for request)
- Create: `services/finance/internal/domain/tqmsample/doc.go` (package doc only; real types arrive in Q010/Q012)
- Create: `services/finance/migrations/postgres/000612_create_tqm_sample_doc_counter.{up,down}.sql`
- Create: `services/finance/migrations/postgres/migrations_tqm_sample_doc_counter_612_test.go`
- Modify: `cmd/server/main.go` (construct + `financev1.RegisterTqmSample*ServiceServer`, next to `RegisterShadeServiceServer` ~L1193), `internal/delivery/grpc/server.go` (`SetServingStatus("finance.v1.TqmSampleMasterService"|"finance.v1.TqmSampleRequestService", SERVING)`), `internal/delivery/grpc/auth_interceptor.go` (method→permission map, codes from Task 4)
- Test: `internal/delivery/grpc/tqm_sample_permission_map_test.go`

**Interfaces:**
- Consumes: generated services from Task 2; permission codes from Task 4 (strings only, no runtime dep).
- Produces: table `tqm_sample_doc_counter(doc_kind VARCHAR(20), period_key INT, last_no INT NOT NULL DEFAULT 0, updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), PRIMARY KEY(doc_kind, period_key), CHECK doc_kind IN ('MGT_PD','SMA','TQM_SUPP','TQM_RECV','TQM_MKT'), CHECK last_no >= 0)`. Q012 owns the `INSERT ... ON CONFLICT ... RETURNING` query.

- [ ] **Step 1: Failing tests.**
  - Migration round-trip (pattern of `migrations_unlink_mc_speed_eff_610_test.go`): `UpTo(611)` → `UpTo(612)` → assert table exists; insert `('XXX',2026)` fails CHECK; insert `('SMA',2026)` twice fails PK; down to 611 → table gone; up again OK.
  - Permission map test: for every method in `financev1.TqmSampleMasterService_ServiceDesc.Methods` and `TqmSampleRequestService_ServiceDesc.Methods`, `getRequiredPermission("/finance.v1.<Svc>/<Method>")` is non-empty and has prefix `finance.tqmsample.`.
- [ ] **Step 2:** `INTEGRATION_TEST=true go test ./migrations/postgres -run TqmSampleDocCounter612 -v` and `go test ./internal/delivery/grpc -run TqmSamplePermissionMap` → FAIL.
- [ ] **Step 3:** Implement migration, handlers, registration, map entries (mapping: List/Get/Export/Download→`.view`, Create/Import→`.create`/`.import`, Update→`.update`, Deactivate→`.delete`, Submit/Approve/Reject/Revise/Cancel/Duplicate→same-named action on `request`; master entities `lookup`, `color`, `basecolor`, `supplier`; history→`request.view`).
- [ ] **Step 4:** Tests PASS; `make migrate-up && make migrate-down && make migrate-up` on local DB OK; start finance, `grpcurl -plaintext localhost:50051 grpc.health.v1.Health/Check -d '{"service":"finance.v1.TqmSampleRequestService"}'` → `SERVING`.
- [ ] **Step 5:** Lint pre-flight + `make test`; commit `[Q001] ...`; docs (ACCEPTANCE 0.2).

### Task 4 (Q003): IAM roles, menus, permissions
**Model:** sonnet (seed SQL following 000079/000094; the role grants are fixed in this plan)

**Files:**
- Create: `services/iam/migrations/postgres/000102_seed_tqm_sample_roles_menus_permissions.{up,down}.sql` (pattern: `000079_seed_ppc_roles_menus_permissions`, CHECK widen: `000094`)
- Create: `services/iam/migrations/postgres/migrations_tqm_sample_102_test.go` (pattern: `migrations_mb_roles_099_test.go`)

**Interfaces — Produces** (consumed by Task 3's map and all later tasks):
- Roles: `TQM_SAMPLE_REQUESTER, TQM_SAMPLE_OFFICER, TQM_SAMPLE_LAB, TQM_SAMPLE_APPROVER, TQM_SAMPLE_DESPATCH, TQM_SAMPLE_ADMIN`.
- Permissions: `finance.tqmsample.{lookup,color,basecolor,supplier}.{view,create,update,delete,import,export}`; `finance.tqmsample.request.{view,create,update,submit,approve,reject,revise,cancel,duplicate,export}`.
- `chk_permission_action` = the 43 values of 000094 **+ `revise`** (down restores the 43).
- Grants: ADMIN → all master perms + request.view; REQUESTER → request.{view,create,update,submit,cancel,duplicate,revise} + master view; OFFICER → REQUESTER set + request.export; APPROVER → request.{view,approve,reject}; LAB, DESPATCH → request.view + master view (phase 2 adds their own); SUPER_ADMIN → all (per 000090 convention).
- Menu: top-level `TQM` → group `Sample` → children Master, Permintaan, Lab Trial, Pengiriman, Feedback, Laporan (paths under `/tqm/sample/...`). Lab Trial/Pengiriman/Feedback/Laporan are seeded now but get `is_active=false` until their phase.

- [ ] **Step 1: Failing test:** up to 102 → 6 roles exist; `finance.tqmsample.request.approve` granted only to `TQM_SAMPLE_APPROVER` (+ SUPER_ADMIN); `revise` permission exists; down to 101 → none of the above remain and inserting action `revise` fails CHECK; up again OK.
- [ ] **Step 2:** `INTEGRATION_TEST=true go test ./migrations/postgres -run TqmSample102 -v` → FAIL.
- [ ] **Step 3:** Write migration (idempotent `ON CONFLICT DO NOTHING`; down deletes by code prefix `finance.tqmsample.%` / `TQM_SAMPLE_%` and menu codes).
- [ ] **Step 4:** Test PASS; on dev stack assign a user `TQM_SAMPLE_REQUESTER`, log in, TQM menu visible; user without role sees none.
- [ ] **Step 5:** Commit `[Q003] ...`; docs (ACCEPTANCE 0.4).

### Task 5 (Q004): Finance customer master + Oracle sync
**Model:** sonnet (mirrors shade sync + ppc customer source one-to-one)

**Files:**
- Create: `goapps-shared-proto/finance/v1/customer.proto` (`CustomerService`: `ListCustomers, GetCustomer, CreateCustomer, UpdateCustomer, DeactivateCustomer, SyncCustomers`) → lint/breaking/gen-all.
- Create: `services/finance/migrations/postgres/000613_create_mst_customer.{up,down}.sql` — table `mst_customer`, columns copied from `ppc/migrations/postgres/000036_create_customer.up.sql` (same names, TEXT strings, `customer_source IN ('ORACLE','MANUAL')`, unique `customer_code`, lower() indexes).
- Create: `services/finance/internal/domain/customer/{entity.go,repository.go,errors.go}`, `internal/application/customer/{create,get,list,update,sync}_handler.go`, `internal/infrastructure/postgres/customer_repository.go`, `internal/infrastructure/oracle/customer_repository.go`, `internal/delivery/grpc/customer_handler.go` — all mirroring the `shade` equivalents one-to-one (`shade.Source` → `customer.Source` with `ListCustomers(ctx) ([]customer.Sourced, error)`; SELECT and frozen-flag logic ported from `ppc/internal/infrastructure/oracle/customer_source.go`).
- Modify: `cmd/server/main.go` (wire like shade, incl. graceful degradation when Oracle is absent ~L906), `server.go` health, `auth_interceptor.go` map.
- Create: IAM `000103_seed_finance_customer_permissions.{up,down}.sql`: `finance.master.customer.{view,create,update,delete,sync}`, menu "Customer" under Master Finance, granted like `finance.master.shade.*` (000089/000090).

**Interfaces — Produces:** `customer.Repository` with `GetByCode(ctx, code string) (*customer.Customer, error)`. Q012 uses it to snapshot `customer_name`.

- [ ] **Step 1: Failing tests** (port `shade/sync_handler_test.go`):
  - `TestSync_DoesNotOverwriteManual`: existing MANUAL `C001` name "X", Oracle has `C001` name "Y" → name stays "X", source MANUAL.
  - `TestSync_FrozenDeactivates`: Oracle `CUST_FRZ_FLAG_NUM=1` → `customer_is_active=false`, row not deleted.
  - `TestSync_Idempotent`: run twice → second result reports 0 inserted, 0 updated.
  - Migration round-trip 612→613→612→613.
- [ ] **Step 2:** Run → FAIL.
- [ ] **Step 3:** Implement per Files.
- [ ] **Step 4:** Tests PASS; run sync against local DB with MGTDAT creds; `SELECT count(*) FROM mst_customer WHERE customer_is_active` equals Oracle `SELECT count(*) FROM MGTDAT.OM_CUSTOMER WHERE NVL(CUST_FRZ_FLAG_NUM,0) <> 1`.
- [ ] **Step 5:** Lint pre-flight; commit per repo `[Q004] ...`; docs (ACCEPTANCE 0.5).

---

**Order:** Task 1 → Task 2 → {Task 3, Task 4, Task 5} (Task 3's map strings must match Task 4; Task 5 takes migration 000613 after Task 3's 000612).
**Status 2026-11-20:** Tasks 1–5 implemented on local `feat/tqm` (not pushed). Batch reviews A (T2+T3) and B (T4+T5) done; B's one Important finding (000103 down FK order) is fixed. The final whole-branch review is deferred by the owner. Ledger: `docs-markdown/.superpowers/sdd/2026-11-19-fase-0-fondasi/progress.md`.
**Reviewers:** opus for review of Q002 and the whole-branch review at the end; sonnet for per-task review of Q001/Q003/Q004.
**Not planned here:** Phase 1 (Q010–Q015). It gets its own plan once G0 has passed, per ACCEPTANCE.
