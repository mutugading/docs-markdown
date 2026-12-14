# Shipment Control: PIB status, kurs and HS tariff from CEISA 4.0

**Size:** project. **Date:** 2026-12-14. **Status:** reviewed, waiting for approval (A + B, K1, T3). Updated the same day with the
official portal specs (API key, `/v2/openapi` paths, NITKU, response shapes).
**Background:** `ceisa-openapi-portal.md` (the official API specs from openapi.beacukai.go.id,
pulled 2026-12-14, raw files in `portal-specs/`) and `ceisa-h2h.md` (older notes from the slides
and Postman collection). Where they disagree, the portal wins.

## Why
Exim retypes PIB results (PIB no., SPPB no., actual duties) from CEISA into the import file, and
opens CEISA by hand to see whether a shipment has cleared customs. They also want delays to be
visible without asking. CEISA 4.0 has an H2H status API we can call with our own login plus an
H2H API key.

## Goals
- Every open import file with a full Aju number is checked against CEISA on a schedule, and its
  PIB/SPPB/duty fields and status are filled in from the answer, with no retyping.
- A **"Check CEISA now"** button on the import file runs the same check for that one file.
- Exim is notified when CEISA reports something they must act on (red lane, customs asking for
  documents, SPPB issued).
- The import list shows how long a file has been waiting at customs.
- **Kurs (K1):** the weekly customs rate for every non-USD currency Exim uses is added to
  `ship_kurs_pajak` from CEISA daily, so nobody imports it by Excel.
- **HS tariff (T3):** a new HS code's rates are prefilled from CEISA, in the tariff master and from
  the estimate's "HS not in the tariff master" message.

## Non-goals
- **Vessel ETA.** CEISA does not track ships. ETA from a ship-tracking service is a separate project.
- **Sending PIB/PEB to CEISA.** Not asked for, and the document schema (PIA) is behind a login;
  the public portal spec only says "Sesuai JSON Schema Dokumen Pabean".
- **Lartas, BC 1.1 manifest lookups.** Small later add-ons on the same client.
- **Past kurs weeks.** CEISA's kurs call has no date; it only gives the current week.
- **A periodic tariff comparison (T1) or auto-overwriting the tariff master (T2).** Picked T3:
  prefill only. Rate changes on existing HS rows still surface through the PIB variance.
- **Preference (FTA) rates** unless the reference tariff response carries them.
- **Export side (PEB/NPE status on `ShipExportSi`).** Same API, but not asked for. Later.

## Anti-goals
- The sync silently clears a file whose document checklist is incomplete (the manual path needs an
  override reason for that; the sync must never skip it).
- A CEISA outage or expired login goes unnoticed for days while Exim assumes the data is current.
- CEISA credentials end up in logs, the database, or the repo.

## Blockers before building (Exim must answer)
1. Who files the PIB: PT. Mutu Gading's own CEISA account, or the EMKL's?
2. Do we have a CEISA login **and an H2H API key**? Every data call needs both headers:
   `beacukai-api-key: <key>` and `Authorization: Bearer <access_token>`. The key comes from
   registering for Host to Host in the Portal Pengguna Jasa (approval comes by email). Prod gateway
   is `apis-gw.beacukai.go.id`; the dev gateway `apisdev-gw.beacukai.go.id` timed out from our
   network (probably IP allow-listed), so ask how to get dev access too.
3. Can that login read the status of a PIB the EMKL filed for us? The spec says `/status/{nomorAju}`
   *"hanya dapat mengambil dokumen yang statusnya Host to Host"*: only documents **sent through
   H2H**. A PIB the EMKL typed into the CEISA web portal may not show up at all. **Test:** log in,
   call `GET https://apis-gw.beacukai.go.id/v2/openapi/status/{26-digit aju}` for one real
   EMKL-filed PIB, save the JSON response.

If (3) fails, stop: the whole status sync depends on it, and access has to be arranged with the
EMKL (or the EMKL has to file through H2H) first. If it succeeds, the saved JSON is the
**reference sample** for the field mapping below and for the test fixtures. The PIA guide
(response codes) should be exported by whoever gets the login.

## Constraint found: the stored Aju is only 14 digits
The CEISA Aju is 26 digits: office (4) + document code (2, `20` = PIB) + filer code (6) +
date `YYYYMMDD` (8) + sequence (6). The app validates and stores only the **last 14**
(date + sequence), e.g. `20251204000398` (`ShipImportFileData::rules()` `size:14`; `ship_bill` /
`ship_provision` columns are `varchar(14)`). The status API needs all 26. The 12-digit prefix
depends on the customs office and on **who filed** (blocker 1), so it cannot be rebuilt reliably.

## Approaches
- **A. Scheduled check, every ~30 minutes, per open file.** Removes manual status checking.
- **B. Button only, on the import file.** Smallest, but someone still has to remember to look.
- **C. One daily company-wide pull, matched by Aju.** `GET /status?idPerusahaan=` takes the
  company's 22-digit **NITKU** (not the NPWP) and returns only documents **not yet picked up**, so
  it behaves like a queue: a response fetched once is gone. Fewer calls, but a day stale, its
  response schema is undocumented (`{}`), and if anyone else (the EMKL's software) reads the same
  queue we miss updates.

**Picked: A + B.** The schedule and the button call the same service; the button is for when Exim
wants fresh data right now.

Kurs and tariff:
- **K1. Daily job adds the week's rate to `ship_kurs_pajak` (picked).** The estimate's lookup
  (`ShipKursPajakResolver`: ERP first, table second) is unchanged.
- K2. Live CEISA call inside the estimate. Dropped: the estimate would depend on CEISA uptime and
  only work for the current week.
- T1. Prefill + weekly comparison of all active HS rows. T2. Weekly job overwrites the master.
- **T3. Prefill only (picked).** Smallest; the master stays hand-owned.

Also add to blockers (3): save one reference response each for `GET /v2/openapi/referensi/kurs/valuta`
and `GET /v2/openapi/tarif-hs?kodeHs=&tanggal=YYYY-MM-DD`. The spec's examples (in
`ceisa-openapi-portal.md`) are enough to start, but real responses are better fixtures.

## Design

### Data (one migration on `ship_import_file`, `oracle_mgthris`)
| Column | Type | Meaning |
|---|---|---|
| `sif_ceisa_aju_no` | varchar(26), nullable, unique | Full Aju, pasted by Exim from CEISA |
| `sif_sppb_date` | date, nullable | SPPB date (needed for "time at customs") |
| `sif_ceisa_status` | varchar(100), nullable | Latest CEISA status/response label, as CEISA words it |
| `sif_ceisa_lane` | varchar(10), nullable | Customs lane (green/yellow/red etc., CEISA's code) |
| `sif_ceisa_checked_at` | timestamp, nullable | Last successful check |
| `sif_ceisa_error` | varchar(500), nullable | Last failure message for this file; cleared on success |

*My call:* the full Aju is a **new field**, not a widened `sif_aju_no`. The 14-digit value is
copied into bills, provisions and vouchers (`flex_16`), and changing it ripples through all of those.
Rule: when the full Aju is entered, its last 14 digits must equal `sif_aju_no`; if `sif_aju_no` is
empty it is filled from them. Only files with `sif_ceisa_aju_no` are checked.

### Code (Finance module, existing patterns)
- `config/config.php` → `finance.ceisa`: `enabled` (env `CEISA_ENABLED`, default `false`),
  `gateway` (default `https://apis-gw.beacukai.go.id`), `username`, `password`, `api_key`,
  `timeout`. Credentials and key only from `.env`.
- `CeisaClient` (`Services/Transaction/Shipment/Ceisa/`):
  - login: `POST {gateway}/v1/openapi-auth/user/login` with `{"username","password"}`, read
    `access_token`. No API key needed for login. (`/nle-oauth/v1/user/login` also answers on prod;
    use it only if the portal path fails.)
  - every other call: `{gateway}/v2/openapi/...` with **both** `beacukai-api-key` and
    `Authorization: Bearer` headers.
  - caches the token a bit under its lifetime (read `expires_in` if the login response has it, fall
    back to 14 min), logs in again once on a 401. There is a `POST /v1/openapi-auth/user/update-token`
    refresh call, but its request/response are undocumented; don't use it until someone confirms
    the shape. Logging in again is enough at a 30-minute schedule.
  - `status(string $aju): array`. Uses Laravel `Http`, like `DjpFakturPajakScanService`.
    No interface (one implementation); tests use `Http::fake()`.
- `ShipCeisaSyncService`: `syncFile(ShipImportFile)` and `syncOpen()`. Maps the response onto
  the file (mapping below), saves through the import file repository so the activity log records
  every change, then applies status moves and notifications.
- Command `finance:shipment:ceisa-sync {--file=} {--dry-run}`, scheduled in
  `FinanceServiceProvider` `everyThirtyMinutes()->withoutOverlapping()`, only when enabled.
- Log channel `ceisa_sync` in `config/logging.php` (daily, 60 days). Request/response bodies
  logged; the login body, the token and the API key header never are. The status response's
  `dataRespon[].Pdf` (base64 PDF) is cut out before logging; it can be large.

### Which files are checked
Status `DRAFT`, `ESTIMATED` or `SUBMITTED_PIB`, with `sif_ceisa_aju_no` set. `CLEARED` / `CLOSED`
are skipped by the schedule. The button works on any file that is not `CLOSED`.

### Field mapping (to be confirmed against the reference sample)
The spec gives the response shape of `GET /v2/openapi/status/{nomorAju}`:
`dataStatus[]` (`kodeStatus`, `nomorDaftar`, `tanggalDaftar`, `waktuStatus`, `keterangan`) and
`dataRespon[]` (`kodeRespon`, `nomorDaftar`, `tanggalDaftar`, `nomorRespon`, `tanggalRespon`,
`waktuRespon`, `keterangan`, `pesan[]`, `Pdf`). Latest entry = newest `waktuStatus` / `waktuRespon`.

| CEISA response | Import file field |
|---|---|
| `nomorDaftar`, `tanggalDaftar` (PIB registration) | `sif_pib_no`, `sif_pib_date` |
| `nomorRespon`, `tanggalRespon` of the SPPB response (`kodeRespon` from the PIA guide) | `sif_sppb_no`, `sif_sppb_date` |
| BM, PPN, PPnBM, PPh paid | `sif_act_duty_bm/ppn/ppnbm/pph`, `sif_act_duty_total` |
| Lane (from `kodeRespon` / `keterangan`, e.g. the SPJM response = red) | `sif_ceisa_lane` |
| Latest `keterangan` | `sif_ceisa_status` |

The documented response has **no duty fields**; duties are probably only inside the billing PDF
(`/respon/billing`). Unless the reference sample shows otherwise, the duty row drops out of scope
and Exim keeps typing those; everything else stands.

*My call:* **CEISA fills, and overwrites only while nothing depends on the value.**
- Empty field → CEISA fills it. Empty CEISA value never blanks a field.
- Typed value differs → CEISA overwrites it **only while the file is before `CLEARED` and no
  provision or bill has copied it yet** (`ShipProvisionService::importFileFields()` copies PIB no./
  date and SPPB no.). After that the field is left alone, the mismatch goes into `sif_ceisa_error`
  and Exim is notified (`CeisaMismatch`), because a silent change would leave provisions, bills and
  vouchers disagreeing with the file.
- Every change is in the activity log with the old value (causer: the user who pressed the button,
  or none for the schedule; description "from CEISA").
- A CEISA value that does not fit the field's rules (e.g. PIB no. over the 10 characters the
  provision/bill columns hold) is not written; it goes into `sif_ceisa_error`.

*My call, duties:* the file totals and the item duties (`sit_act_duty_*`, used per item by
`ShipPibVarianceService`) must never disagree. If the response carries per-item duties that can be
matched to `ship_import_item` lines, fill both levels. If it only carries totals, **duties stay
manual** (out of scope) rather than writing totals that contradict the items. Decide from the
reference sample.

### Status moves
*My call:* the sync passes **the same checks as the screen**, not only `transitionTo()`'s. The
screen (`ShipImportFileInput::transitionTo()`) first validates the DTO rules
(`ShipImportFileData::submitPibRules()` incl. estimate/header rules, `clearRules()`), then calls
the service. The sync does the same; when the rules fail it **still fills the fields**, skips the
move, and records which rule failed in `sif_ceisa_error`. One step per check: a `DRAFT` file never
jumps to `CLEARED` in a single sweep; it must pass `SUBMITTED_PIB` first with its estimate in place.
- PIB no. + PIB date arrive and file is before `SUBMITTED_PIB` → move to `SUBMITTED_PIB` through
  `ShipImportFileService::transitionTo()` (keeps its checks, incl. SKB).
- SPPB arrives → move to `CLEARED` through `transitionTo()` **only if the document checklist is
  complete**. If not, fill the SPPB fields, stay put, and notify Exim "SPPB issued, checklist
  incomplete". The sync never supplies an override reason.
- A rule failure from `transitionTo()` is stored in `sif_ceisa_error`, not thrown out of the sweep.
- Duty actuals filled → the existing PIB variance trigger in `ShipEximNotifyService` picks it up
  on its next run; nothing new needed.

### Notifications
New cases in `ShipNotifyTriggerEnum`, sent through the existing notify log (same idempotence key
pattern: trigger + file + state, so each state is said once) to role `Exim - Import`:
- `CeisaRedLane`: file put on the red lane.
- `CeisaCustomsRequest`: customs asked for documents / a clarification response.
- `CeisaSppbBlocked`: SPPB issued but checklist incomplete (see above).
- `CeisaMismatch`: CEISA differs from a value that is already copied or the file is cleared.
- `CeisaSyncFailing`: login failed or CEISA unreachable for the whole sweep; at most once per day.

Which CEISA response codes mean "red lane" and "customs request" is read from the PIA guide /
reference sample and kept as a small map in the service.

### Screens
- **Import file page (`ShipImportFileInput`):** a "Full Aju (CEISA)" input next to the Aju; an
  editable "SPPB date" next to the SPPB no. (files without a full Aju still need it to stop the
  "waiting" count; *my call*); a
  "Check CEISA now" button (same permission as editing the file, throttled to once a minute per
  file, hidden when `finance.ceisa.enabled` is false); a small line under it: lane badge, CEISA
  status, "checked 12 min ago", or the last error in red.
- **Import list (`ShipImportFileList`):** a "Customs" column: lane badge, plus "waiting N days"
  when there is a PIB date and no SPPB date (N = days since PIB date). Sortable.

```
Aju 20251204000398   Full Aju (CEISA) [04032001234520251204000398]
[ Check CEISA now ]   RED lane · SPJM issued · checked 12 min ago
```

### Kurs (K1)
- `CeisaClient::kursAll(): array`: one call, `GET /v2/openapi/referensi/kurs/valuta`, returns every
  currency (`data[]`: `kodeValuta`, `namaValuta`, `nilaiKurs`). One request a day instead of one
  per currency. (`GET /v2/openapi/kurs/{kodeValuta}` gives a single `nilaiKurs` if ever needed.)
- Command `finance:shipment:ceisa-kurs {--dry-run}`, scheduled `dailyAt('07:30')`, only when enabled.
- Currencies: *my call*, the distinct `sii_currency` on import invoices of the last 12 months,
  minus USD (the ERP holds USD). No config list to maintain.
- Per currency: the response has **no validity period and no KMK number**, so use the KMK week,
  Wednesday to Tuesday, containing today. Then:
  - no active row covers that period → insert one (`skp_kmk_no` empty, created by `CEISA`),
    through `ShipKursPajakService` so `GuardsValidityPeriods` and the activity log apply;
  - a row already covers it with the same rate → nothing;
  - a row covers it with a different rate → leave it, log, notify `Exim - Import`
    (`CeisaKursMismatch`, once per currency and week). A hand-keyed row is never overwritten.
- USD: compare CEISA with the ERP rate (`ShipKmkRateRepository`) and send the same mismatch
  notice if they differ; never write USD.

### HS tariff prefill (T3)
- `CeisaClient::tariff(string $hsCode, string $date): array`:
  `GET /v2/openapi/tarif-hs?kodeHs={8 digits}&tanggal=YYYY-MM-DD`. The response is
  `posTarif[]` rows of `kodeJenisPungutan` + `tarif`; map by `kodeJenisPungutan`: `BM` →
  `shh_bm_pct_mfn`, `PPN` → `shh_ppn_pct`, `PPNBM` → `shh_ppnbm_pct`, `PPH` → `shh_pph_pct` (exact
  codes for PPnBM/PPh to be confirmed from a real response). No description in the response, so
  `shh_description` stays typed by hand.
- **Tariff master (`ShipHsTariffManager`)**: in the create form, a "Fill from CEISA" button next to
  the HS code (date = valid-from, default today). Fills the form; the user still saves. On edit too,
  for rechecking a row by hand.
- **Import file estimate**: where `ShipBmResolver` reports "HS … is not in the tariff master", a
  "Add from CEISA" button fetches the rates and opens the same create form prefilled; saving re-runs
  the estimate. Shown only to users with `finance-shipment-master-manage` (the tariff master's
  gate); others keep today's message.
- CEISA not answering or an unknown HS → a plain message; the user types rates as today.

### Tests (Pest, SQLite, `Http::fake` with the reference sample)
Kurs: inserts a new week; same rate does nothing; different rate never overwrites and notifies
once; USD never written but compared; currencies come from recent invoices. Tariff: prefill maps
fields and does not save; unknown HS shows the message; the estimate button is hidden without
`finance-shipment-master-manage`.

Status sync:
Mapping fills fields; CEISA overwrites a typed value and logs it; no overwrite once copied into a
provision/bill or once cleared (`CeisaMismatch` instead); empty value never blanks; too-long PIB no.
rejected; failing DTO rules fill fields but skip the move; no `DRAFT` → `CLEARED` jump; moves to
`SUBMITTED_PIB`; clears only with a complete checklist, otherwise notifies `CeisaSppbBlocked`;
token cached and re-login on 401; every data call sends both the API key and bearer headers, login
sends no API key; API key and token never appear in the log; outage sets `sif_ceisa_error` and sends `CeisaSyncFailing` once;
full Aju last-14 rule; `--dry-run` writes nothing.

## Left to the builder
Class/method names, exact column sizes, the lane/response-code map (from the PIA guide), the
throttle mechanism, menu: none needed (no new page).
