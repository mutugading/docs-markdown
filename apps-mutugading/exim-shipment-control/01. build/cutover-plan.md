# Shipment Control — legacy cut-over plan

Written 2026-11-25. This is the whole path from today to switching off the legacy Shipping screens: what
to decide, what to test, what to prepare, the night itself, and the month after.

The night has its own document, [`cutover-runbook.md`](cutover-runbook.md), with every command and gate.
This plan does not repeat it; it says **when** each part of the runbook happens and what has to be true
before it starts.

---

## 0. Where we stand today

| | State |
|---|---|
| Code | Done. Provision, settlement, vouchers, repair, reports, dashboard, masters. 1,455 shipment tests green |
| Masters on production | Seeded (14 cost types, 4 ports), unique guards applied |
| Pre-flight on production | Ran 2026-09-28: 0 RED, 5 AMBER |
| Backfill on production | **Already ran 2026-09-28 (run id `20260928-090646`) — with legacy still open.** It is now two months stale |
| Live test on production | 2026-09-28, up to Submit only. Nine issues found ([`live-test-2026-09-28.md`](live-test-2026-09-28.md)) |
| Cut-over date (Q6a) | **Not set** |

**The stale backfill decides the shape of the night.** Every legacy document edited since 2026-09-28 no
longer matches its copy, and the daily 05:30 check has been reporting that. `--resume` only picks up
*new* legacy documents, not edits to ones already copied. So the plan is: **roll back the September run on
the night and run the backfill again from scratch** (§5). The rollback only removes migrated rows;
anything raised in the new app is kept.

Before relying on that, find out whether anyone has been using the new app on production since September
(§3, step 3). If they have, the rollback will refuse for documents they edited, and those need a decision
first.

---

## 1. Decisions to get before anything is scheduled

| # | Decision | Who | Blocks |
|---|---|---|---|
| 1 | **The cut-over date and hour** (Q6a). Pick an evening with no month-end closing in the following week | Finance + requester | Everything below |
| 2 | Who signs off UAT, and who is in the room on the night | Finance | §2, §5 |
| 3 | The three behaviour changes users will feel on day one are accepted (see §4.4): **Confirm no longer posts**, import settlements now need **Submit** first, a pay date only comes with a payment voucher | Finance | Go-live |
| 4 | Facility codes: keep "pick from the master only", or bring back auto-registering typed codes (gap G6, `gap-analysis.md` §3 #13) | Finance | UAT of PIB lines |

Q13 (may a report recompute history) does not block the cut-over.

---

## 2. Testing (start now, finish before T-14d)

**Test on the dev database (192.168.0.7), never production.** Confirm and Post write real vouchers into
the ERP; on production Finance would have to reverse them by hand. Check `DB_HOST` before every session.

### 2.1 Automated

```bash
php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment
ACTIVITY_LOGGER_DB_CONNECTION= php artisan test --parallel --processes=4 tests/Feature/Finance/Shipment   # what CI sees
```

Both green on the release commit. Record the commit hash in the sign-off.

### 2.2 Fix list before UAT starts

- [ ] Re-check the nine live-test issues and mark each fixed or accepted:
      empty Invoice column in Choose provision; insurance amounts shown as IDR; stale PO remaining on a
      provision; duplicate-PO warning incomplete and missing on settlement; invoice 1 not following the
      header; PIB No./Date required with no `*`; Confirm shown on a draft import settlement; status trail
      skips Submitted after a revoke; amounts only update after a round trip.
- [x] Import provision opened at an exchange rate of 1, and PIB's rate and IDR bank currency stayed after
      switching away from PIB — fixed 2026-11-25 (`89b27993`).

### 2.3 User acceptance (Exim + Finance, on dev)

One person keys, one checks. For every script: the document saves, prints, and after Post the voucher
appears in Orion with the right accounts, amounts and number series.

**Export provision**
- [ ] EDN from a sales contract: EDN picker, containers, tariff pull (`RATE`, `FIX`, and a multi-band
      `TIER` that should produce one line per band)
- [ ] SHIP, INS (insurance from the EDNs), COMM (commission + agent vendor switch)
- [ ] Submit → Revoke → Amend → Submit → Confirm → **Post** → EPJV in Orion

**Import provision**
- [ ] PIB: rupiah, Kas Negara, duty columns, kurs pajak of the PIB date, BPS on Post
- [ ] EMKL: tariff by port, PIB No./Date copied to the PIB provision with the same AJU
- [ ] SHIP: opens on the day's USD rate, ADVP on Post
- [ ] Copy from provision; pull from BL (if import BL files are in use)
- [ ] Duplicate vendor invoice number refused across provisions

**Settlement**
- [ ] From one provision invoice: billed = provisioned, variance 0
- [ ] Merging several provisions for one vendor
- [ ] Direct (no provision): flagged "Not provisioned"
- [ ] Third-party vendor lines left for their own vendor
- [ ] Faktur pajak picker
- [ ] Import: Submit → Confirm (new step) → Post → IBJV / BPS / ADVP / BPJ
- [ ] Provision closes by itself when nothing is left to bill

**Around the documents**
- [ ] Missing-voucher repair: delete a test voucher in the dev ERP, repair from the dashboard and from
      `finance:shipment:repair-vouchers --dry-run`
- [ ] Prints (transaction + voucher), the Excel reports, the import/export dashboard
- [ ] Permissions with a real user from each role: export-only, import-only, Finance (needs `-generate` to
      Post), a viewer. Each sees only its own menus and is refused the rest
- [ ] Master pages: change a tariff and check an old provision still shows its old price

**Side by side with legacy (the V9 check that was waived)**
- [ ] Key 3 export and 3 import documents in both systems on dev with the same inputs. Compare line
      amounts, totals in IDR and USD, and the voucher lines. Any difference must be on the list of
      expected changes (§4.4, `gap-analysis.md` §4: progressive `TIER`, PPh, rounding); anything else is
      a bug.

**Gate:** every box ticked or accepted in writing by Finance, and the fix list closed.

---

## 3. Preparation (T-14d → T-1d)

| When | Step | Who |
|---|---|---|
| T-14d | Deploy the release that passed UAT to production | IT |
| T-14d | Pre-flight on production: `finance:shipment:preflight --limit=50`. Must exit 0. Read the AMBERs, compare with 2026-09-28 (34 dropped pay dates, 162 lines with no account) | IT |
| T-14d | **Check for real use of the new app on production since September:** count `ship_provision` / `ship_bill` rows with no `*_legacy_sys_id`, and migrated rows modified after 2026-09-28. Anything found is listed and a decision taken before the night | IT |
| T-14d | Read the last daily verify report in Log Viewer: how many legacy documents changed since September. This is how much the re-run will catch | IT |
| T-7d | Account verification against **production** (`FM_ACNT_COMP`, company `002`) green | IT + Finance |
| T-7d | **2027 accounting periods and document counters keyed** for EPJV, IPJV, EBJV, IBJV, ADVP, BPS, BPJ. Without them every posting dated January 2027 is refused. **Due before the first January posting — that is five weeks away** | Finance |
| T-7d | Roles hold the right `finance-shipment-*` permissions (seeder, then a check per role); sidebar menus visible | IT |
| T-7d | Short training for Exim and Finance on the behaviour changes (§4.4) and the new Post button | IT + Finance lead |
| T-3d | Announce the date and hour to everyone who keys legacy Shipping documents | Finance |
| T-1d | Freeze legacy master edits (`SHP_MASTER`, `SHP_ACTIVITIES`, `SHP_MASTER_COST`) | Finance |
| T-1d | Dry run on production: `finance:shipment:backfill --dry-run`, report read | IT |

---

## 4. Reference for the days around the night

### 4.1 Commands (inside the app container)

| Command | Use |
|---|---|
| `finance:shipment:preflight --limit=50` | Legacy data checks. Must exit 0 |
| `finance:shipment:backfill --dry-run` | Full run, writes nothing, writes a report |
| `finance:shipment:backfill --rollback={runId}` | Undo a run. Refuses if migrated documents were edited since; `--force` discards those edits |
| `finance:shipment:backfill --chunk=100 --force` | The real run. Note the run id from the last line |
| `finance:shipment:backfill --resume` | Re-take only the documents of failed chunks, after fixing their data |
| `finance:shipment:verify-backfill --sample=50` | V1–V10 reconciliation |
| `finance:shipment:repair-vouchers --as={nik} --dry-run` | Clear voucher references the ERP no longer has |

Reports land in `storage/logs/` and show in the Log Viewer page.

### 4.2 Where things are tested

| What | Where |
|---|---|
| Backfill, pre-flight, verify, rollback guard | `tests/Feature/Finance/Shipment/ShipBackfillTest.php`, `ShipPreflightTest.php` |
| Legacy parity of the import provision | `ShipProvisionLegacyParityTest.php` |
| Workflow and posting | `ShipProvisionWorkflowTest.php`, `ShipBillWorkflowTest.php`, `ShipVoucherPostingTest.php` |
| Voucher repair | `ShipVoucherRepairCommandTest.php` |

### 4.3 Who to call

Fill in before the night: IT on duty, Finance lead, DBA, Orion/ERP contact.

### 4.4 What users will notice

Full list: `gap-analysis.md` §4 (B1–B18). The ones that change daily work:

- **Confirm only confirms; Post raises the vouchers**, and Post needs the `-generate` permission.
- Import settlements go **Submit → Confirm**, not straight to Confirm.
- A pay date is only set when a payment voucher is raised.
- `TIER` tariffs are progressive: multi-band quantities price **higher** than legacy, and match the
  vendor's invoice.
- A vendor invoice number cannot repeat for the same vendor.
- The provision closes by itself when nothing is left to bill.

---

## 5. The night (T-0, out of hours)

Follow [`cutover-runbook.md`](cutover-runbook.md) §T-0. In order:

1. [ ] **Legacy read-only.** Remove the write permission in the legacy app. Confirm with one user that
       Save is gone.
2. [ ] **Roll back the September run:** `finance:shipment:backfill --rollback=20260928-090646`.
       If it refuses, it names the documents edited in the new app — apply the decision taken at T-14d.
       Do not `--force` without the say-so of whoever edited them.
3. [ ] **Backfill:** `finance:shipment:backfill --chunk=100 --force`. Write down the run id. Check the
       report for *Pay date taken from the payment voucher* (hundreds of times; 920 in September) and
       *Number sequence advanced* (twice).
4. [ ] Failed chunks, if any: fix the legacy data behind them (through the legacy screen, not SQL), then
       `--resume`.
5. [ ] **Verify:** `finance:shipment:verify-backfill --sample=50`. Everything green, or roll back (§7).
6. [ ] **Permissions:** run `FinanceRolesAndPermissionsSeeder`, check each role.
7. [ ] **Smoke test on production**, with Finance watching:
       - open 3 migrated export and 3 import documents and compare with the legacy screen;
       - create one real provision (a document due anyway, not a test), Submit, Confirm. Post only if
         Finance wants it posted that night.
8. [ ] Go / no-go called by Finance. Write the time and the run id into the runbook.

---

## 6. After go-live

| When | Check | Gate |
|---|---|---|
| T+1d 08:00 | Daily verify (05:30) green in Log Viewer; Exim and Finance can work; first Post of the day lands in Orion | Day-1 acceptance |
| T+1d → T+7d | Someone from IT available to Exim/Finance during office hours; every reported problem logged against this document | |
| T+7d | Daily verify green; no discrepancy open | **Day-7 acceptance — T029 closed** |
| T+30d | Legacy Shipping routes removed; legacy stays readable in the database | Finance agrees |

---

## 7. Going back

At any point on the night or after:

```bash
finance:shipment:backfill --rollback={runId}
```

then give the write permission back in the legacy app. The legacy tables were never written, so legacy
works exactly as before. After go-live, the rollback refuses for documents already worked on in the new
app; past day 1 the realistic way back is fixing forward, not rolling back.
