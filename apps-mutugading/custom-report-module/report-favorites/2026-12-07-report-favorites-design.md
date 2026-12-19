# Report Favorites - design (small change)

## Intent
On the Reports page (`/dashboard/reports`, `ReportCatalog`), users star the reports they use most
so those reports sit in a Favorites card at the top, instead of making users scroll through every group. Favorites follow the
user across PCs/browsers, so they are stored in Oracle.

## Goals / non-goals
- Goal: a star in the top-right of every report card toggles that report in/out of a "Favorites" card.
- Goal: the Favorites card sits at the top, hidden when empty; a starred report also stays in its group.
- Goal: the search box filters the Favorites card like any other card.
- Non-goal: ordering/drag-sorting favorites (sorted by name), favorites anywhere else (sidebar, viewer).
- Anti-goal: a favorite must never show a report the user can no longer open.

## Approaches
- **A. Livewire toggle + re-render (picked).** One round trip per click; reuses the existing visibility filter.
- B. Optimistic Alpine toggle - instant, but about twice the code and the screen can drift from the DB.
- C. localStorage - no table, but does not follow the user across devices. Ruled out by the user.

## Design
- **Table `rpt_favorites`** on `oracle_mgthris`, prefix `RF_`: `rf_id` (auto), `rf_report_id`
  (FK -> `rpt_definitions.rd_id`, cascade delete), `rf_user_id` VARCHAR2(30) (FK -> `HM_EMP_DATA.HMEMD_SYS_ID`),
  `rf_created_at`. Unique (`rf_user_id`, `rf_report_id`). Same migration shape as `rpt_runs`
  (`migrationKey`, `DISABLE_MIGRATIONS`, `hasTable` guard, `down()`).
- **Model `RptFavorite`**, **`RptFavoriteRepositoryInterface` + `EloquentRptFavoriteRepository`**:
  `idsFor(string $userId): array`, `toggle(string $userId, int $reportId): void`. Bound in
  `RepositoryServiceProvider`.
- **`ReportCatalog::toggleFavorite(int $id)`**: aborts 403 unless the user `can("report.view.{$id}")` and the
  report is active; then toggles. `render()` builds `favorites` from the already-filtered visible reports
  intersected with `idsFor()`, so lost access or an inactive report drops out automatically.
- **View**: the Favorites card is first, with the same card grid. Each report card becomes a `relative` wrapper holding
  the existing `<a>` plus an absolutely positioned `<button wire:click="toggleFavorite(id)">` star
  (`fas fa-star` yellow when on, `far fa-star` gray when off, FA5), with `aria-label`/`aria-pressed`.
  The search index gets the Favorites card as an extra entry.
- **Tests**: one Pest feature file - toggling on/off, the 403 for a report without permission, and a favorite with access revoked
  not rendered.
- Update `Modules/Report/CLAUDE.md` table list.

## Left to the builder
Exact Tailwind classes, wire:key names, Favorites card icon (`fas fa-star`).
