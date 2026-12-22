# Import BL: BM rates learned from typed rates — design

Status: approved 2026-12-18 (short design, small change)

## Intent

Finance retypes the same BM % for the same HS code on every import BL, because the HS Tariff and HS
Preference masters are empty (0 rows on dev) and nothing typed on a BL ever reaches them. A rate typed
once should resolve by itself on the next BL.

## Goals / non-goals / anti-goals

- Goal: a rate typed on a BL lands in the master on save, so the next BL's Resolve Rates finds it.
- Goal: learned rows are visibly unreviewed, like auto-registered Ports ("Never reviewed").
- Non-goal: learning from the actual PIB duty (`sit_act_duty_bm`). Typed rates only.
- Anti-goal: a BL silently overwriting a row someone maintained by hand.
- Anti-goal: a correction typed on a BL being thrown away by the next Resolve Rates.

## Approaches considered

- **A. Read the last typed rate from earlier BLs** (new `LEARNED` source, masters untouched). Safest for
  the masters and the exposure figure.
- **B. Write typed rates into the masters on save, flagged Never Reviewed** — **chosen by the user**,
  following the Ports pattern (`shp_auto_registered`, `registerForeignPort()`). The masters fill
  themselves and the review filter is where mistakes are caught.
- C. Suggestions list promoted by a reviewer. Most work; retyping continues until reviewed.

Known risk accepted with B: an item with a preference rate typed but no scheme picked teaches that rate
as MFN, which makes the next BL's refused-claim exposure read zero. Caught through the Never Reviewed filter.

## Design

**When it learns.** Inside `ShipImportFileService::save()` (same transaction), for every item with
`bm_source = MANUAL`, a normalised HS code and a `bm_pct`:

- No scheme → upsert MFN row in `ship_hs_tariff` (`shh_bm_pct_mfn = bm_pct`).
- Scheme + origin → upsert `ship_hs_preference` row keyed (HS, origin, scheme) with `shr2_bm_pct = bm_pct`;
  and, if `bm_pct_fallback` is filled, upsert the MFN row with it.

**Never Reviewed flag.** New boolean column on each table (`shh_auto_registered`,
`shr2_auto_registered`, default false), via an idempotent `hasColumn`-guarded migration, Ports style.
Learned rows set it true. Editing the row on its master page clears it.

**Overwrite rules.**
- A reviewed row (flag false) is never touched by a BL.
- A row still Never Reviewed is updated to the latest typed rate.
- A new learned row: `valid_from` = the BL's rate date (PIB date, else BL date, else today), no
  `valid_to`, active. PPN / PPnBM / PPh left null so the usual defaults apply. The match for "existing
  row" is the row the resolver would read at that date.
- Flush the HS repository cache after learning.

**Master pages.** HS Tariff and HS Preference managers get what Ports has: "Never reviewed" badge with
tooltip, the `_unreviewed-filter` partial (`unreviewedOnly`), a "Reviewed" export column.

**On the BL screen.** An item resolved from a Never Reviewed row shows the usual `MFN` / `PREFERENCE`
badge plus a small "Never reviewed" hint.

**Rate-edit fix.** Editing an item's BM % by hand switches its `bm_source` to `MANUAL` (via
`updatedInvoices` on a `.bm_pct` key), so the correction stands through Resolve Rates, asks for a reason,
and is learned on save.

## Left to the builder

- Where the learning lives (a small service called from `save()`, repository methods on
  `ShipHsRepositoryInterface`).
- Activity log wording, tooltip text, docs update in `Modules/Finance/docs/shipment-control.md` §8.
- Tests: learn MFN, learn preference + fallback, reviewed row untouched, unreviewed row updated,
  manager filter, rate-edit flips to MANUAL.
