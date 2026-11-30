# Prompt: next session — plan TQM Phase 1

Paste everything below the line into a new Claude Code session started in `/home/mike/Projects/goapps`.

---

Plan **Phase 1 of the TQM Sample module** (tasks Q010–Q015). Use the `superpowers:writing-plans` skill. Write the plan only; do not implement anything.

## Read first (in this order)
1. `docs-markdown/goapps/tqm/CONTEXT.md`: conventions, code locations, git rules.
2. `docs-markdown/goapps/tqm/TASKS.md`: the Q010–Q015 blocks, including their Ref, Dep and Model fields. Then read only what each task's Ref line points to (PRD sections, LEGACY-MAP L-codes, TQ-xx in DECISIONS).
3. `docs-markdown/goapps/tqm/PRD.md` §3a: decisions K1–K10. K10 (2026-11-20) is new: base color code and priority are free text; money is per-advice `currency_code`, default USD, with currencies from Oracle `SELECT CURR_CODE, CURR_DECIMAL FROM MGTDAT.FM_CURRENCY`.
4. `docs-markdown/goapps/tqm/BACKLOG.md` → "Temuan review fase 0": findings to fold into Phase 1 tasks (page_size clamp, permission-map test checking actions, customer_code max_len 30→50, HTTP gateway routes, IAM 000102 test harness).
5. The Phase 0 plan as a format reference: `docs-markdown/goapps/tqm/plans/2026-11-19-fase-0-fondasi.md`.

## Where Phase 0 left the code (verify with `git log`; don't trust this list blindly)
- The code lives in git worktrees on the **local** branch `feat/tqm`, **not pushed**: `/home/mike/Projects/goapps/.wt-tqm/{goapps-shared-proto,goapps-backend,goapps-frontend}`. Plan and later implement there, never in the main checkouts.
- **Proto:** `finance/v1/tqm_sample_master.proto` and `tqm_sample_request.proto` (services `TqmSampleMasterService` and `TqmSampleRequestService`), plus `finance/v1/customer.proto` (`CustomerService`). Every TQM RPC and message carries the `TqmSample` prefix, e.g. `CreateTqmSampleRequest` and `TqmSampleRequest`. Read the proto files for exact names.
- **Backend:**
  - The TQM handlers are stubs that return Unimplemented.
  - The method→permission map in `services/finance/internal/delivery/grpc/auth_interceptor.go` is complete, and `permission_coverage_test.go` pins its counts.
  - Finance migrations: 000612 `tqm_sample_doc_counter`, 000613 `mst_customer`.
  - IAM migrations:
    - 000102: roles `TQM_SAMPLE_*`, the TQM → Sample menu, 41 `finance.tqmsample.*` permissions, and action `revise`.
    - 000103: `finance.master.customer.*` permissions.
  - The customer domain is in `services/finance/internal/domain/customer`. Check which lookup method exists; Q012 needs a customer by code.
- **Frontend:** only generated types so far. The menus `/tqm/sample/master` and `/tqm/sample/requests` are active in IAM but their pages 404 (Q014/Q015). Ask whether to hide them until then.
- **Status:** final whole-branch review of Phase 0 is deferred. ACCEPTANCE G0 has evidence but 0.1 (push) and 0.2 (CI) are pending. ACCEPTANCE says the next phase should not *start* before G0 is closed, so tell me if that should block implementation; planning is fine.

## Environment facts
- Toolchain: `export PATH=$HOME/.local/go/bin:$HOME/go/bin:$PATH` gives go, buf, the protoc plugins, migrate and golangci-lint.
- **Codegen drift:** `make gen-all` rewrites ~100 unrelated backend and ~70 frontend generated files, because local plugin versions differ from the ones that produced the committed code. Commit only the generated files of protos you touched and `git restore` the rest. Put this rule in the plan's Global Constraints.
- **Migration numbers:** next free are finance 000614 and IAM 000104. Recheck before writing the plan.
- **Oracle (read-only, MGTDAT):** use the BI ETL `oracle:` connection. Credentials are the five `ORACLE_*` vars in `goapps-backend/services/finance/.env.local`. Load only those five; line 12 of that file is malformed. Never print them.
- **Local DB:** the v2 stack is on :5440/:6440. Run migrations only against throwaway DBs (testcontainers or a scratch DB in `goapps-v2-postgres`); ask before migrating the shared dev DB.
- `dev.sh` in the workspace root runs the services from `.wt-tqm/`, using `.env.local` files copied from the main checkout.

## How I want the plan
- One task per Q0xx. Merge or split only when there's a clear reason, and say why.
- **Model per task:** keep TASKS.md's suggestions unless you argue otherwise. Q012 (state machine + concurrent numbering) is the Opus task; the rest are Sonnet. The maximum is Opus.
- **Execution:**
  - Subagent-driven.
  - **No per-task review.** Use batched reviews after a few related tasks (e.g. backend Q010+Q011, then Q012+Q013, then frontend Q014+Q015), plus one final Opus whole-branch review.
  - Stop and report to me after each task.
- Fill the Review Focus section with real risks, e.g. numbering under concurrency, the per-role transition table, revise snapshots, the COLOR→SAMPLE source validation (K1), decimal money with currency_code, and Excel import of ~4,346 colors.
- Q011's lookup CSV goes to TQM for approval before the final mapping loads. Plan for that wait; don't block other tasks on it.
- Save the plan to `docs-markdown/goapps/tqm/plans/2026-11-20-fase-1-master-request.md`.
- Don't push anything and don't commit the docs repo without asking.
- File changes go through Edit/Write, not Bash.
- End by asking me to review the plan.
