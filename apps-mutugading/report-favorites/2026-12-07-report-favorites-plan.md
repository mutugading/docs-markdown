# Report Favorites Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A star on every report card on `/dashboard/reports` toggles the report in/out of a Favorites card pinned at the top.

**Architecture:** New Oracle table `rpt_favorites` + model + repository in the Report module. `ReportCatalog` gets
`toggleFavorite()`; `render()` derives the Favorites list from the reports the user can already see, so the
existing access filter also governs favorites. Livewire re-render, no custom JS beyond the existing search index.

**Tech Stack:** Laravel 12, Livewire 3, Pest 4 (SQLite in CI), Oracle (`oracle_mgthris`), Font Awesome 5.

**Spec:** `.docs-me/superpowers/report-favorites/2026-12-07-report-favorites-design.md`

## Global Constraints

- Connection `oracle_mgthris`; lowercase column names; prefix `rf_`.
- Migration shape copies `Modules/Report/database/migrations/2026_09_15_100000_create_rpt_runs_table.php`
  (`migrationKey = 'rpt_favorites'`, `DISABLE_MIGRATIONS`, `hasTable` guard, `down()`), and must run on SQLite.
- Icons are FA5: `fas fa-star` (on), `far fa-star` (off). No `wire:navigate`.
- User key = `auth()->user()->getKey()` (`HMEMD_SYS_ID`, string ≤30).
- Tests: `php artisan test --parallel --processes=4 <file>`; format: `vendor/bin/pint --parallel --dirty`.
- Commits follow `.github/COMMIT_CONVENTION.md`, scope `report`. Never push.

## Review Focus

1. Starring a report the user cannot view (forged `toggleFavorite(id)` call) → 403, nothing written. *(Task 2 test)*
2. Permission revoked after starring → the report disappears from Favorites (and its group). *(Task 2 test)*
3. Report set to draft/inactive after starring → not shown in Favorites. *(Task 2 test)*
4. Double-click / toggling twice → back to not-favorited, never a duplicate row (unique index). *(Task 1 test)*
5. Definition deleted → its favorite rows go too (FK cascade). *(Task 1 test)*

---

### Task 1: `rpt_favorites` table, model, repository

**Files:**
- Create: `Modules/Report/database/migrations/2026_12_07_100000_create_rpt_favorites_table.php`
- Create: `Modules/Report/app/Models/MgtHris/RptFavorite.php`
- Create: `Modules/Report/app/Interfaces/Master/RptFavoriteRepositoryInterface.php`
- Create: `Modules/Report/app/Repositories/Master/EloquentRptFavoriteRepository.php`
- Modify: `Modules/Report/app/Providers/RepositoryServiceProvider.php` (bind + add to `provides()`)
- Test: `tests/Feature/Report/ReportFavoriteRepositoryTest.php`

**Interfaces:**
- Produces: `RptFavoriteRepositoryInterface::idsFor(string $userId): array` (list of `int` report ids),
  `toggle(string $userId, int $reportId): bool` (returns the new state: `true` = now favorited).

Table: `rf_id` int autoIncrement; `rf_report_id` int, FK `rpt_fav_fk_report` → `rpt_definitions.rd_id` on delete cascade;
`rf_user_id` string(30), FK `rpt_fav_fk_user` → `HM_EMP_DATA.HMEMD_SYS_ID`; `rf_created_at` timestamp useCurrent;
unique (`rf_user_id`, `rf_report_id`) named `rpt_fav_uq_user_report`. Model: `$timestamps = false`, `$fillable` the two ids.

- [ ] **Step 1: Write the failing tests** (use existing helpers `reportEmployee()`, `reportGroup()`, `reportDefinition()`)
  - `it('toggles a favorite on and off')`: `toggle($uid, $id)` → `true`, `idsFor($uid)` → `[$id]`; toggle again → `false`, `idsFor` → `[]`.
  - `it('keeps favorites per user')`: user A toggles; `idsFor(B)` → `[]`.
  - `it('removes favorites when the definition is deleted')`: toggle, `$definition->delete()`, `RptFavorite::count()` → `0`.
    (If SQLite FKs are off in the suite, assert via repository `idsFor` after deleting and note it; don't add app-level cleanup.)
- [ ] **Step 2: Run** `php artisan test --parallel --processes=4 tests/Feature/Report/ReportFavoriteRepositoryTest.php` → FAIL (class not found).
- [ ] **Step 3: Implement** migration, model, interface, repository (toggle = delete where matches; if 0 rows deleted, create), binding.
- [ ] **Step 4: Run** same command → PASS.
- [ ] **Step 5: Commit** `feat(report): add rpt_favorites table and repository`

### Task 2: Star button + Favorites card on the catalog

**Files:**
- Modify: `Modules/Report/app/Livewire/ReportCatalog.php`
- Modify: `Modules/Report/resources/views/livewire/report-catalog.blade.php`
- Modify: `Modules/Report/CLAUDE.md` (add `rpt_favorites` / `RF_` / `RptFavorite` row to the table list)
- Test: `tests/Feature/Report/ReportCatalogTest.php` (append)

**Interfaces:**
- Consumes: `RptFavoriteRepositoryInterface::idsFor()`, `::toggle()` from Task 1.
- Produces: `ReportCatalog::toggleFavorite(int $id): void`; view var `$favorites` (Collection of `RptDefinition`, sorted by `rd_name`).

- [ ] **Step 1: Write the failing tests**
  - `it('stars a visible report and lists it under Favorites')`: grant view, `->call('toggleFavorite', $id)`, `->assertSee('Favorites')`, `assertSeeHtml('aria-pressed="true"')`.
  - `it('unstars a report on a second click')`: call twice → `assertDontSee('Favorites')`.
  - `it('refuses to star a report the user cannot view')`: no grant, `->call('toggleFavorite', $id)->assertForbidden()`, `RptFavorite::count()` → `0`.
  - `it('drops a favorite once view access is revoked')`: grant, toggle, `$user->revokePermissionTo("report.view.{$id}")`, fresh `Livewire::test` → `assertDontSee('Favorites')`.
  - `it('drops a favorite once the report is inactive')`: grant, toggle, set `rd_status` `inactive` → `assertDontSee('Favorites')`.
- [ ] **Step 2: Run** `php artisan test --parallel --processes=4 tests/Feature/Report/ReportCatalogTest.php` → new tests FAIL.
- [ ] **Step 3: Implement the component.** Inject the repository in `boot()`. `toggleFavorite`: `abort_unless` the definition exists, is `ReportStatusEnum::Active`, and `$user->can("report.view.{$id}")` (403); then `toggle()`. In `render()`, collect the visible reports from the already-built `$groups` (`flatMap` of `reports`), keep those whose id is in `idsFor()`, `sortBy('rd_name')->values()`, and pass them as `favorites`, plus `favoriteIds` for the star state.
- [ ] **Step 4: Implement the view.**
  - Move the report card into a partial `Modules/Report/resources/views/livewire/partials/report-card.blade.php`, used by both loops via `@include('report::livewire.partials.report-card', ['report' => ..., 'favoriteIds' => ..., 'show' => '<x-show expression>'])`.
  - Card = `<div class="relative">` wrapping the existing `<a>` (add `pe-10` so text clears the star) and
    `<button type="button" wire:click="toggleFavorite({{ $report->rd_id }})" class="absolute top-3 end-3" aria-label="Favorite" aria-pressed="true|false">` with the `fas fa-star text-yellow-400` / `far fa-star text-gray-400` icon and `wire:loading.attr="disabled"`.
  - Favorites card is rendered first, only `@if ($favorites->isNotEmpty())`, title with `fas fa-star` icon and "Favorites", `wire:key="report-group-favorites"`.
  - Search: prepend the Favorites entry to `$searchIndex` (`['favorites', [...names+descriptions]]`) when non-empty and shift group indexes by that offset so `groupShown`/`cardShown` keep working.
- [ ] **Step 5: Run** the catalog test file and `tests/Feature/Report/AcceptanceCriteriaTest.php` → all PASS. Run `vendor/bin/pint --parallel --dirty`.
- [ ] **Step 6: Check in the browser** that clicking the star doesn't follow the link, the card moves into or out of Favorites, and search filters Favorites. Do this in both light and dark mode.
- [ ] **Step 7: Commit** `feat(report): favorite reports from the catalog`
