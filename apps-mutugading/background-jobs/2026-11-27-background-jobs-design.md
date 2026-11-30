# Background Jobs: Horizon + Commands page — design

Date: 2026-11-27 · Status: draft, awaiting approval · Owner/user: Mike (only user for now)

## Why

Today there is no way to see what the queue and the scheduler are doing without the server shell:
which jobs are waiting, running or failed, when a scheduled command last ran and how long it took,
or whether it ran at all. One-off commands such as `finance:shipment:backfill` can only be run over SSH.
The goal is to see and act on all of this from the browser.

## What gets built: two screens

| Screen | For | Built with |
|---|---|---|
| **Queue** (`/horizon`) | Waiting, running, completed, failed jobs; retry failed ones; per-queue wait and throughput | Laravel Horizon, stock UI |
| **Commands** (ERP page in Core) | Scheduled commands (next run, last run, history with duration, run now) and every module command runnable from a form, with history and output | Our own Livewire page; scheduled runs recorded by `spatie/laravel-schedule-monitor`, manual runs in the activity log |

## Goals

- Queue: see waiting / running / failed jobs and retry failed ones (Horizon covers this as-is).
- Scheduler: for every scheduled command, show schedule, next run, last run + result, run history with
  duration, and a "Run now" button.
- Ad-hoc commands: run any `Modules\*` artisan command not on a block list, with its arguments and options
  filled in through a form, whether or not it is scheduled, and keep a history (who, options, start, end,
  duration, exit code, output). The schedule monitor never sees these runs, so they go in the activity log
  and the History tab shows both.
- Long commands (backfills) run with a real timeout, never twice at once, and never inside a web request.

## Non-goals (for now)

- Alerts (Slack / email on failure or long waits). Horizon and the schedule monitor's late/failed flags make them easy to add later.
- Live streaming of command output. Output appears when the run ends; the page polls status meanwhile.
- Cancelling a running command.
- Users other than Mike; friendly labels or per-team views.
- Capturing the console output of *scheduled* runs (most write to their own log channels). Only manual
  runs store output.

## Anti-goals (a failure even if it works)

- Any path that runs a shell string, or an artisan command outside the allowed list, from the browser.
- A manual run of a scheduled command overlapping its scheduled run.
- A command running inside the HTTP request (a hung backfill holding a PHP-FPM worker).
- `/horizon` reachable by anyone without the permission, or on the career host.

## Constraints (found in the project)

- Production and staging are bare-metal, deployed by `.github/scripts/deploy.sh` and
  `deploy-staging.sh`; the queue is a bare `php artisan queue:work --queue=high,default,low` with no other
  flags (so today: 60 s timeout, 1 try) and no Supervisor. Reverb runs as systemd unit
  `apps-reverb.service`, restarted from the deploy scripts. `php artisan migrate --force` is commented out
  in `deploy.sh`: new migrations are run by hand in production.
- Production queue driver is Redis (stated by Mike; not visible in the repo, where `.env.example` says
  `database`). Failed jobs go to `failed_jobs` (`database-uuids` driver).
- All processes (web, scheduler, Horizon) run on one host, so the scheduler's overlap locks work on the
  current cache store even if it is `file` (*my call: no cache migration in this change*; switch locks to
  Redis if workers ever move to a second host).
- 62 scheduled entries, registered in each module's service provider inside `$this->app->booted(...)`;
  all `->command(...)` except one `->call(...)` (`website:sweep-dsr-exports`). 43 use `withoutOverlapping()`;
  some (Transporter) also use `->when()` gates such as `GoLiveGate::enabled()`. None use `runInBackground()`.
- `finance:shipment:backfill` asks for confirmation in production (`confirmToProceed`), has `--dry-run`,
  `--resume`, `--rollback`, `--force`. Its `--force` also lets `--rollback` discard edits made after migration.
- `/horizon` is outside the ERP layout; its gate must check our permission on `HmEmpData`. On the career
  host `ResolveSite` already 404s any route not named `career.*`.
- Every new page needs route + breadcrumb + `cm_menus` migration in the same change; permissions follow
  `core-<area>-<action>`.

## Approaches considered

- **A. Record scheduled runs with `spatie/laravel-schedule-monitor`; run commands through one queued job
  on a dedicated `ops` queue (picked).** No recorder of our own, real timeout, lock against overlap, runs
  visible in Horizon too. Cost: a manual run waits if another `ops` run is in progress.
- **B. Start `php artisan …` as a background process from the web request.** Immediate start, but no
  timeout, nothing cleans up after a hang or restart, invisible to Horizon, overlap handling is ours.
- **C. `schedule:test` for "Run now".** Least code, but only covers scheduled commands (backfill still
  needs A or B) and ignores the overlap lock.

Scheduled-run history: **`spatie/laravel-schedule-monitor` (picked)** over our own `CM_COMMAND_RUNS`
table + listener on the `ScheduledTask*` events. The package listens to the same four events, keeps one row
per scheduled entry plus a log row per start/finish/fail/skip, and already knows "last run", "failed" and
"late" (grace time). It does not record runs that do not come from the scheduler, so manual runs need their
own home (see 4).

Command list: **every command whose class is under `Modules\`, minus a block list in config** (picked over
a hand-kept allow list, since there is a single trusted user).

## Design

### 1. Horizon (Queue screen)

- Install `laravel/horizon`; publish config and `HorizonServiceProvider`.
- Supervisors in `config/horizon.php` (both environments, values from env where they differ):
  - `supervisor-main`: queues `high,default,low`, `balance=auto`, min 1 / max 5 processes,
    `timeout=300`, `tries=1`, `memory=512`, `maxTime=3600` (from `docker/compose.prod.yaml`; prod's bare
    worker uses Laravel defaults today, so this raises its timeout from 60 s to 300 s — keep
    `REDIS_QUEUE_RETRY_AFTER` above it).
  - `supervisor-ops`: connection `redis-ops`, queue `ops`, exactly 1 process, `tries=1`,
    `timeout = OPS_QUEUE_TIMEOUT` (default 14400 = 4 h, *my call*).
- New queue connection `redis-ops` in `config/queue.php`: same Redis, `retry_after` = ops timeout + margin,
  so a long run is never handed to a second worker.
- Gate: `HorizonServiceProvider::gate()` passes only when the user is an `HmEmpData` holding
  `core-background_jobs-run` (Horizon cannot split read vs retry, so the stronger permission guards it).
- Schedule `horizon:snapshot` every five minutes (Core service provider) so metrics charts fill.
- Cutover, production **and staging** (*my call: same change for both*): new systemd unit
  `apps-horizon.service` (`php artisan horizon`, `Restart=always`, same user as the web app);
  `deploy.sh` and `deploy-staging.sh` replace `php artisan queue:restart` with
  `php artisan horizon:terminate`. By hand at switchover: stop the bare `queue:work`, run the new
  migrations, install and enable the unit. A sample unit file and these steps go in the docs (builder picks
  the file).
- Docker: dev and prod compose `queue` service runs `php artisan horizon` instead of `queue:work/listen`.
- Failed jobs recorded before the switch stay in `failed_jobs`; `queue:retry` still works on them.

### 2. Scheduled-run history: `spatie/laravel-schedule-monitor` (v4, supports Laravel 12)

- Install the package; publish its config and migration. The migration goes into
  `Modules/Core/database/migrations` with `$connection = 'oracle_mgthris'` and the usual
  `migrationDisabled()` guard. It creates `monitored_scheduled_tasks` (one row per scheduled entry:
  name, cron, last started / finished / failed / skipped, grace time) and
  `monitored_scheduled_task_log_items` (one row per start / finish / fail / skip, `meta` JSON with runtime,
  memory, exit code, and output when stored).
- Oracle check for the builder: `monitored_scheduled_task_log_items` is 34 characters, so it needs
  Oracle 12.2+ long identifiers; if the server is older, publish the migration with shorter table names
  and point the custom models at them.
- Two thin Core models extending the package models, set in `config/schedule-monitor.php` `models`, only
  to pin `$connection = 'oracle_mgthris'` (the package models use the default connection, which is SQLite
  in CI and not where Core keeps its tables).
- `delete_log_items_older_than_days` = 90; schedule `model:prune --model=<Core log item model>` daily.
- The package's own subscriber records starting / finished / failed / skipped from Laravel's
  `ScheduledTask*` events. No listener of our own.
- The closure entry `website:sweep-dsr-exports` gets `->monitorName('website:sweep-dsr-exports')`;
  without a name the package ignores closures.
- **`php artisan schedule-monitor:sync` after every deploy** (add to `deploy.sh` and
  `deploy-staging.sh` after the cache commands, and to the Docker app entrypoint). An entry that is not
  synced is silently not recorded. Oh Dear is not used; leave its config empty.
- Skips: Laravel fires `ScheduledTaskSkipped` both when a `->when()` gate says no and when a
  `withoutOverlapping()` lock is held, and the package records both the same way. That's acceptable: all
  `->when()`-gated entries today (Transporter) run daily, so at most one skip row a day each. (This drops
  the earlier "record only lock skips" rule.)
- Output of scheduled runs is still not captured (non-goal); `->storeOutputInDb()` can be added to a single
  entry later if one turns out to need it.

### 3. Manual-run history: activity log (no new table)

Manual runs do not come from the scheduler, so the package never sees them. They go in the existing
activity log (`oracle_mgthris`, read through Core's `ActivityLog` model), log name `background-commands`,
one entry per run, created when it is queued and updated by the job as it moves on:

| `properties` key | Notes |
|---|---|
| `command`, `parameters` | name and validated arguments / options |
| `status` | `queued`, `running`, `succeeded`, `failed`, `skipped` (enum `CommandRunStatusEnum`) |
| `exit_code`, `started_at`, `finished_at`, `duration_ms` | |
| `output` | last 64 KB of output, or the exception message |

`causer` = the user who queued it. Prune with `activitylog:clean background-commands --days=90`, scheduled
daily. Builder checks that the `properties` column holds 64 KB on Oracle (CLOB); if not, cut the tail
shorter.

### 4. Running commands (manual)

One queued job `RunArtisanCommand` (Core), connection `redis-ops`, queue `ops`, `tries=1`:
- Created by the page with the command name + validated parameters; its activity log entry is written as
  `queued` first, so the page shows it immediately. That same entry is the audit record of who ran what.
- If the command is a scheduled entry with `withoutOverlapping()`, take the scheduler's own lock
  (`EventMutex` for that event) for the run and release it after; if held, end as `skipped`.
- Any manual run also takes a cache lock `command-run:{name}`, so the same command never runs twice
  manually at once.
- Runs `Artisan::call($name, $params, $bufferedOutput)` non-interactively; stores exit code, duration,
  output tail on the activity log entry. Exceptions → `failed` with message.
- A manual run of a scheduled command shows in History (manual) only, not in that entry's schedule
  history; the package records only what `schedule:run` starts.

### 5. Commands page (Core Livewire)

Route `dashboard.module-core.background-commands`, permission `core-background_jobs-view`;
any action needs `core-background_jobs-run`. Three tabs:

```
Background Commands                                   [Open Queue (Horizon) ↗]
[ Scheduled ] [ All commands ] [ History ]

Scheduled
Command                              Schedule        Next run           Last run            Result    Took
mis:credit-overtime-balance          */5 * * * *     27 Nov 14:35       27 Nov 14:30        ✓ ok      4.2s   [Run now]
mis:generate-holiday-overtime 🔒     0 2,8 * * *     28 Nov 02:00       27 Nov 08:00        ✗ failed  1m12s  [Run now]
process:milestone-refill             30 1 1 * *      1 Dec 01:30        — never recorded                     [Run now]
  (row click → its run history)

All commands  [search…]
finance:shipment:backfill   Migrate the legacy Shipping documents…   [Run…]
  Run… → modal form built from the signature:
    --direction [      ]  --from [    ]  --to [    ]  --chunk [500]
    [x] --dry-run   [ ] --resume   [ ] --force
    [Queue run]

History  [command ▾] [status ▾] [date range]
27 Nov 14:31  finance:shipment:backfill --dry-run   manual · Mike   ⟳ running 2m…
27 Nov 14:30  mis:credit-overtime-balance           schedule        ✓ 4.2s   exit 0
  (row → drawer with parameters and output)
```

- **Scheduled tab** reads `Schedule::events()`: expression, description, `withoutOverlapping` (🔒), next run
  (`nextRunDate()`), joined by monitor name to its `monitored_scheduled_tasks` row (last started /
  finished / failed, runtime from the latest log item). **Late** and **failed** come from the package's
  `lastRunFinishedTooLate()` / `lastRunFailed()` (grace time default 5 min, per entry with
  `->graceTimeInMinutes()`), no missed-run logic of our own. An entry with no monitor row shows "not synced"
  (means `schedule-monitor:sync` was not run). Row click → that entry's log items.
- **History tab** merges two sources, newest first: package log items (trigger `schedule`) and
  `background-commands` activity log entries (trigger `manual`). Filters apply to both; paginated per source
  and merged in the service (*builder may split it into two sub-tabs if the merge gets awkward*).
- **All commands tab**: `Artisan::all()` where the class namespace starts with `Modules\`, minus
  `config('core.background_jobs.blocked_commands')` (wildcards via `Str::is`).
- **Run form** built from the command's `InputDefinition`: arguments and value options → text inputs with
  defaults, flag options → checkboxes, array options → comma-separated input. Only names in the definition
  are accepted; `--dry-run` is ticked by default when the command has it. Options listed in
  `config('core.background_jobs.blocked_options')` are hidden and rejected (starts with
  `finance:shipment:backfill => ['rollback']`). `--force` is shown, unticked, with a note that commands
  asking for confirmation in production abort without it.
- "Run now" on a scheduled row queues the same job with no parameters (the schedule's own arguments, if
  any, are taken from the event's command string). It first checks the entry's `->when()` / `->skip()`
  gates (`filtersPass`); if they say no (e.g. Transporter before go-live) the button is disabled with the
  reason (*my call*). Running the command from the All commands tab is an explicit choice and ignores those
  gates.
- The page polls (`wire:poll`) only while a visible row is `queued` or `running`.
- Breadcrumb, two `cm_menus` rows (the page, and "Queue (Horizon)" → `horizon.index`) under Core's
  system group, both gated per the menu rules. The migration seeds the two permissions but **assigns them to
  no role**; Mike grants them to his own user through the existing role/permission screens (*my call*:
  seeding them to Super Admin would hand "run any module command" to everyone in that role).
- Block list at launch (*my call*): empty for commands, `finance:shipment:backfill => ['rollback']` for
  options. One-off data commands (backfills, merges, refills) stay runnable, since running them is the point;
  dry run is the default where a command has it.

### 6. Tests (Pest, SQLite)

With the package installed, a scheduled test command firing the `ScheduledTask*` events lands log items on
`oracle_mgthris` through our Core models (proves the connection override; the package's own behaviour is
not retested); job runs a test command and stores status, exit code,
output, and honours both locks; command list includes `Modules\` commands and drops blocked ones; form
rejects unknown and blocked options; page and run action gated by the two permissions; Horizon gate denies a
user without `core-background_jobs-run`.

## Decided by Mike

Horizon for the queue, own page for scheduler + commands (two screens); approach A;
`spatie/laravel-schedule-monitor` for scheduled-run history instead of our own table (changed 2026-11-28);
every `Modules\` command minus a block list; Mike is the only user; prod is bare `queue:work`
on Redis.

## Left to the builder

Exact Core group for the menu rows; where the sample systemd unit lives; Horizon process numbers beyond the
defaults above; dev hot-reload for Horizon (`horizon:listen` if workable, else restart after changes);
Oracle identifier length for the package tables (see 2); UI component choices within the UI/Flux rules.
