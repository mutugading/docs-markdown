# Background Jobs (Horizon + Commands page) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** See and act on the queue and the scheduler from the browser: Horizon for jobs, a Core "Background
Commands" page for scheduled commands (history, late/failed, run now) and for running any `Modules\*`
command from a form.

**Architecture:** Horizon replaces the bare `queue:work` and adds a single-process `ops` queue for manual
command runs. `spatie/laravel-schedule-monitor` records scheduled runs (package tables on
`oracle_mgthris`). Manual runs go through one queued job, `RunArtisanCommand`, and are recorded as
activity log entries (`log_name = background-commands`). The page reads both through one repository.

**Tech Stack:** Laravel 12, Livewire 3, Flux UI Pro, `laravel/horizon`, `spatie/laravel-schedule-monitor` ^4,
Spatie Activitylog, Pest 4 on SQLite.

**Spec:** `.docs-me/superpowers/background-jobs/2026-11-27-background-jobs-design.md`

## Global Constraints

- Permissions: `core-background_jobs-view` (page), `core-background_jobs-run` (every action + Horizon). Seeded, assigned to **no role**.
- Ops queue: connection `redis-ops`, queue `ops`, 1 process, `tries=1`, `timeout = env('OPS_QUEUE_TIMEOUT', 14400)`, `retry_after` = timeout + 300.
- Main supervisor: queues `high,default,low`, `balance=auto`, min 1 / max 5, `timeout=300`, `tries=1`, `memory=512`, `maxTime=3600`.
- Package log items kept 90 days (`delete_log_items_older_than_days = 90`); manual-run entries kept 90 days.
- Manual-run output: last 64 KB (65536 bytes) of output, or the exception message.
- Block lists in `Modules/Core/config/background_jobs.php` (`config('core.background_jobs.*')`): `blocked_commands = []`, `blocked_options = ['finance:shipment:backfill' => ['rollback']]`. Wildcards matched with `Str::is`.
- No shell strings, ever: commands run only through `Artisan::call()` with an array of parameters. Every run passes `--no-interaction`.
- Never run a command inside the HTTP request; the page only dispatches.
- Route `dashboard.module-core.background-commands`; menu rows under `core.masters`, gated exactly on the route's permission (see CLAUDE.md "Sidebar & Menu Registration").
- No `wire:navigate`. Font Awesome 5 icon names only. Plain `href` for the Horizon link (opens in a new tab).
- Tests: `php artisan test --parallel --processes=4 <path>`; `vendor/bin/pint --dirty` before each commit; never push.

## Review Focus

1. **Horizon on a non-production APP_ENV**: Horizon lets anyone in when the environment is `local` by default. Expected: gate always applies (Task 1 test `horizon denies a user without the run permission even when env is local`).
2. **Activity logging switched off** (`ACTIVITY_LOGGER_ENABLED=false`): manual runs must still be recorded, because this is their only history. Expected: rows written through the `ActivityLog` model directly, not `activity()` (Task 4 test `records a run even when the activity logger is disabled`).
3. **Worker died mid-run** (server reboot, OOM): the entry stays `running` forever. Expected: shown as `lost` once older than ops timeout + 300 s (Task 4 test `reports a running entry past the ops timeout as lost`).
4. **Forged Livewire call** with a command name that is blocked, not a `Modules\` command, or a blocked/unknown option. Expected: rejected in the service, not just hidden in the UI (Task 3 + Task 5 tests).
5. **Schedule entry added but `schedule-monitor:sync` not run**: expected "not synced" badge rather than a blank or error row (Task 5 test `shows not synced for a scheduled entry with no monitor row`).

---

### Task 1: Horizon, the ops queue, and the cutover

**Files:**
- Modify: `composer.json`, `composer.lock` (`composer require laravel/horizon`)
- Create: `config/horizon.php` (published, then edited), `app/Providers/HorizonServiceProvider.php` (published, then edited)
- Modify: `bootstrap/providers.php`, `config/queue.php` (add `redis-ops`)
- Modify: `Modules/Core/app/Providers/CoreServiceProvider.php` (`horizon:snapshot` every five minutes in `registerCommandSchedules()`)
- Modify: `.github/scripts/deploy.sh:54`, `.github/scripts/deploy-staging.sh:52` (`queue:restart` → `horizon:terminate`)
- Modify: `docker/compose.dev.yaml` and `docker/compose.prod.yaml` `queue` service command → `php artisan horizon`
- Create: `docker/horizon/apps-horizon.service` (sample unit: `ExecStart=/usr/bin/php <app>/artisan horizon`, `Restart=always`, `User=` same as the web app)
- Modify: `docker/README.md` (new "Horizon cutover" section: stop the bare `queue:work`, run new migrations by hand, install + enable the unit; `queue:retry` still works on old `failed_jobs`)
- Test: `tests/Feature/Core/BackgroundJobs/HorizonGateTest.php`

**Interfaces:**
- Produces: queue connection name `redis-ops`, queue name `ops`; config `queue.connections.redis-ops.retry_after`; gate `viewHorizon`.

- [ ] **Step 1: Write the failing tests**

```php
it('lets a user with core-background_jobs-run into horizon', function () {
    $user = bgEmployee('BGJ001'); // helper in tests/Feature/Core/BackgroundJobs/helpers.php, same shape as holderEmployee()
    $user->givePermissionTo(Permission::findOrCreate('core-background_jobs-run', 'web'));
    $this->actingAs($user)->get('/horizon')->assertOk();
});

it('horizon denies a user without the run permission even when env is local', function () {
    app()->detectEnvironment(fn () => 'local');
    $user = bgEmployee('BGJ002');
    $user->givePermissionTo(Permission::findOrCreate('core-background_jobs-view', 'web'));
    $this->actingAs($user)->get('/horizon')->assertForbidden();
});

it('keeps ops retry_after above the ops timeout', function () {
    expect(config('queue.connections.redis-ops.retry_after'))
        ->toBe((int) config('horizon.defaults.supervisor-ops.timeout') + 300);
});
```

- [ ] **Step 2: Run to verify they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/BackgroundJobs/HorizonGateTest.php`
Expected: FAIL (no `/horizon` route).

- [ ] **Step 3: Install and configure Horizon**

`composer require laravel/horizon && php artisan horizon:install`. In `HorizonServiceProvider`:
- `gate()`: `Gate::define('viewHorizon', fn ($user = null) => $user instanceof HmEmpData && $user->can('core-background_jobs-run'))`.
- Override `authorization()` with `Horizon::auth(fn ($request) => Gate::check('viewHorizon', [$request->user()]))` so the local-env bypass is gone.
- Supervisors `supervisor-main` and `supervisor-ops` under `defaults` with the values from Global Constraints; `environments` lists `production`, `staging`, `local`, each just inheriting the defaults.

`redis-ops` in `config/queue.php`: copy of `redis`, `queue => 'ops'`, `retry_after => (int) env('OPS_QUEUE_TIMEOUT', 14400) + 300`.

- [ ] **Step 4: Run tests to verify they pass** (same command; expected PASS)

- [ ] **Step 5: Deploy scripts, Docker, unit file, README** as listed under Files. Check with `bash -n .github/scripts/deploy.sh .github/scripts/deploy-staging.sh` (no output) and `docker compose -f docker/compose.dev.yaml --env-file .env config -q` (exit 0).

- [ ] **Step 6: Commit**

```bash
vendor/bin/pint --dirty
git add composer.json composer.lock config/horizon.php config/queue.php app/Providers/HorizonServiceProvider.php bootstrap/providers.php Modules/Core/app/Providers/CoreServiceProvider.php .github/scripts docker tests/Feature/Core/BackgroundJobs
git commit -m "feat(core): run the queue under Horizon with a separate ops queue"
```

---

### Task 2: Schedule monitor on oracle_mgthris

**Files:**
- Modify: `composer.json`, `composer.lock` (`composer require spatie/laravel-schedule-monitor:^4`)
- Create: `config/schedule-monitor.php` (published; `delete_log_items_older_than_days => 90`, `models` → Core models, Oh Dear left empty)
- Create: `Modules/Core/database/migrations/2026_11_28_090000_create_schedule_monitor_tables.php` (package stub, plus `$connection = 'oracle_mgthris'`, `$migrationKey = 'schedule_monitor_tables'`, `migrationDisabled()` guard, `hasTable` guards, a `down()`)
- Create: `Modules/Core/app/Models/MgtHris/BackgroundJobs/MonitoredScheduledTask.php` and `MonitoredScheduledTaskLogItem.php` (extend the package models; only `protected $connection = 'oracle_mgthris';`)
- Modify: `Modules/Website/app/Providers/WebsiteServiceProvider.php:31` (add `->monitorName('website:sweep-dsr-exports')` to the closure)
- Modify: `Modules/Core/app/Providers/CoreServiceProvider.php` (daily `model:prune --model=<Core log item model>`)
- Modify: `.github/scripts/deploy.sh`, `.github/scripts/deploy-staging.sh` (`php artisan schedule-monitor:sync` right after `config:cache`); the Docker app entrypoint under `docker/php/` the same way
- Test: `tests/Feature/Core/BackgroundJobs/ScheduleMonitorTest.php`

**Interfaces:**
- Produces: `Modules\Core\Models\MgtHris\BackgroundJobs\MonitoredScheduledTask` / `MonitoredScheduledTaskLogItem` (package API: `logItems()`, `last_started_at`, `last_finished_at`, `last_failed_at`, `last_skipped_at`; log item `type`, `meta['runtime']`, `meta['exit_code']`).

- [ ] **Step 1: Write the failing tests**

```php
it('records a scheduled run on oracle_mgthris', function () {
    Artisan::command('bgj:ping', fn () => 0);
    app(Schedule::class)->command('bgj:ping')->everyMinute();

    $this->artisan('schedule-monitor:sync')->assertSuccessful();
    $this->artisan('schedule:run')->assertSuccessful();

    $task = MonitoredScheduledTask::query()->where('name', 'bgj:ping')->firstOrFail();
    expect($task->getConnectionName())->toBe('oracle_mgthris')
        ->and($task->last_finished_at)->not->toBeNull()
        ->and($task->logItems()->pluck('type')->all())->toContain('starting', 'finished');
});

it('gives every scheduled entry a monitor name', function () {
    expect(ScheduledTasks::createForSchedule()->unnamedTasks())->toBeEmpty();
});
```

- [ ] **Step 2: Run to verify they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/BackgroundJobs/ScheduleMonitorTest.php`
Expected: FAIL (class not found).

- [ ] **Step 3: Install, publish, move the migration into Core, add the models and config** as listed under Files.

Oracle: `monitored_scheduled_task_log_items` is 34 characters. Check the dev server with `select value from v$parameter where name = 'compatible'`: 12.2 or later → keep the names. Older → rename both tables (`cm_sched_tasks`, `cm_sched_task_logs`), set `$table` on the two Core models, and note it in the migration's docblock.

- [ ] **Step 4: Run tests to verify they pass** (same command; expected PASS)

- [ ] **Step 5: Commit**

```bash
vendor/bin/pint --dirty
git add composer.json composer.lock config/schedule-monitor.php Modules/Core Modules/Website/app/Providers/WebsiteServiceProvider.php .github/scripts docker/php tests/Feature/Core/BackgroundJobs
git commit -m "feat(core): record scheduled runs with spatie/laravel-schedule-monitor"
```

---

### Task 3: Command catalog: which commands, which options, valid parameters

**Files:**
- Create: `Modules/Core/config/background_jobs.php` (block lists and `ops_timeout` from Global Constraints)
- Create: `Modules/Core/database/migrations/2026_11_28_090100_add_background_jobs_permissions.php` (`Permission::findOrCreate` for the two permissions, no role; `down()` deletes them)
- Create: `Modules/Core/app/Services/BackgroundJobs/CommandCatalog.php`
- Create: `Modules/Core/app/Data/BackgroundJobs/CommandField.php` (plain readonly DTO)
- Test: `tests/Feature/Core/BackgroundJobs/CommandCatalogTest.php` (the fixture command class lives in the same file, `namespace Modules\Core\Tests\Fixtures;`, registered with `Artisan::registerCommand()` in `beforeEach`; signature `bgj:fixture {target} {--dry-run} {--force} {--chunk=500} {--ids=*} {--rollback}`, writes its options to output and returns `(int) $this->option('chunk') === 13 ? 1 : 0`)

**Interfaces:**
- Produces:
  - `CommandCatalog::all(): Collection<string, Command>` (name → command; class starts with `Modules\`, not blocked)
  - `CommandCatalog::find(string $name): Command` (throws `InvalidArgumentException` if not in `all()`)
  - `CommandCatalog::fields(string $name): list<CommandField>` (blocked options removed)
  - `CommandCatalog::validate(string $name, array $input): array` (returns Artisan parameters: `['target' => 'x', '--dry-run' => true, '--ids' => ['1','2']]`; throws `ValidationException` on unknown/blocked names or a missing required argument)
  - `CommandCatalog::scheduledEvent(string $name): ?Event` (the `Schedule::events()` entry whose package task name (`ScheduledTasks::createForSchedule()->uniqueTasks()`, `$task->name()`) equals `$name`)
  - `CommandCatalog::parametersFromEvent(Event $event): array` (event's command string after `artisan` parsed with `StringInput` bound to the command's definition, returned in the same shape as `validate()`)
  - `CommandField { string $name; string $kind /* argument|value|flag|array */; bool $required; mixed $default; string $description; }`

- [ ] **Step 1: Write the failing tests**

```php
it('lists Modules commands and drops blocked ones', function () {
    config(['core.background_jobs.blocked_commands' => ['bgj:*']]);
    $names = app(CommandCatalog::class)->all()->keys();
    expect($names)->toContain('finance:shipment:backfill')
        ->not->toContain('bgj:fixture')->not->toContain('migrate');
});

it('builds fields from the signature, without blocked options', function () {
    config(['core.background_jobs.blocked_options' => ['bgj:fixture' => ['rollback']]]);
    $fields = collect(app(CommandCatalog::class)->fields('bgj:fixture'))->keyBy('name');
    expect($fields['target']->kind)->toBe('argument')->and($fields['target']->required)->toBeTrue()
        ->and($fields['dry-run']->kind)->toBe('flag')
        ->and($fields['chunk']->default)->toBe('500')
        ->and($fields['ids']->kind)->toBe('array')
        ->and($fields->has('rollback'))->toBeFalse();
});

it('turns form input into artisan parameters', function () {
    expect(app(CommandCatalog::class)->validate('bgj:fixture', ['target' => 'x', 'dry-run' => true, 'force' => false, 'ids' => '1, 2']))
        ->toBe(['target' => 'x', '--dry-run' => true, '--ids' => ['1', '2']]);
});

it('rejects unknown and blocked options and non-Modules commands', function (string $name, array $input) {
    config(['core.background_jobs.blocked_options' => ['bgj:fixture' => ['rollback']]]);
    app(CommandCatalog::class)->validate($name, $input);
})->throws(Exception::class)->with([
    'unknown option' => ['bgj:fixture', ['target' => 'x', 'evil' => true]],
    'blocked option' => ['bgj:fixture', ['target' => 'x', 'rollback' => true]],
    'missing argument' => ['bgj:fixture', []],
    'framework command' => ['migrate:fresh', []],
    'shell-looking name' => ['bgj:fixture; rm -rf /', []],
]);
```

- [ ] **Step 2: Run to verify they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/BackgroundJobs/CommandCatalogTest.php`
Expected: FAIL (class not found).

- [ ] **Step 3: Implement `CommandCatalog` and `CommandField`** per Interfaces. Commands come from `Artisan::all()`; read the `InputDefinition` with `$command->getDefinition()`. Unchecked flags and empty values are left out of the result. `--no-interaction` is not part of the definition here; the job adds it.

- [ ] **Step 4: Run tests to verify they pass** (same command; expected PASS)

- [ ] **Step 5: Commit**

```bash
vendor/bin/pint --dirty
git add Modules/Core/config/background_jobs.php Modules/Core/database/migrations/2026_11_28_090100_add_background_jobs_permissions.php Modules/Core/app/Services/BackgroundJobs Modules/Core/app/Data/BackgroundJobs tests/Feature/Core/BackgroundJobs
git commit -m "feat(core): list runnable module commands and validate their options"
```

---

### Task 4: Running a command (job + recorded history)

**Files:**
- Create: `Modules/Core/app/Enums/BackgroundJobs/CommandRunStatusEnum.php` (string-backed: `Queued='queued'`, `Running='running'`, `Succeeded='succeeded'`, `Failed='failed'`, `Skipped='skipped'`, `Lost='lost'`; `label()`, `badgeVariant()`, `isActive(): bool` for Queued/Running)
- Create: `Modules/Core/app/Services/BackgroundJobs/CommandRunService.php`
- Create: `Modules/Core/app/Jobs/BackgroundJobs/RunArtisanCommand.php`
- Create: `Modules/Core/app/Interfaces/BackgroundJobs/CommandRunRepositoryInterface.php`, `Modules/Core/app/Repositories/BackgroundJobs/EloquentCommandRunRepository.php`; bind in `Modules/Core/app/Providers/RepositoryServiceProvider.php`
- Modify: `Modules/Core/app/Providers/CoreServiceProvider.php` (daily `activitylog:clean background-commands --days=90`)
- Test: `tests/Feature/Core/BackgroundJobs/RunArtisanCommandTest.php` (reuses the Task 3 fixture; move the fixture class to `tests/Feature/Core/BackgroundJobs/Fixtures.php`, loaded from `helpers.php`)

**Interfaces:**
- Consumes: `CommandCatalog::find/validate/scheduledEvent/parametersFromEvent` (Task 3).
- Produces:
  - `CommandRunService::queue(string $name, array $input, HmEmpData $by): ActivityLog` (validates, writes the `queued` entry, dispatches the job on `redis-ops`/`ops`)
  - `CommandRunService::queueScheduled(string $name, HmEmpData $by): ActivityLog` (parameters from the event; throws `RuntimeException` with the reason if `! $event->filtersPass(app())`)
  - `CommandRunRepositoryInterface::create(array $properties, HmEmpData $by): ActivityLog`, `update(int $id, array $properties): void`, `find(int $id): ?ActivityLog`, `manualRuns(array $filters, int $limit): Collection`, `scheduledRuns(array $filters, int $limit): Collection` (package log items), `statusOf(ActivityLog $entry): CommandRunStatusEnum` (applies the `lost` rule)
  - Entry shape: `log_name='background-commands'`, `description='Ran {command}'`, `causer` = user, `properties` = `command, parameters, status, exit_code, started_at, finished_at, duration_ms, output`
  - `RunArtisanCommand(int $runId, string $command, array $parameters)`: `$tries = 1`, `$timeout = config('core.background_jobs.ops_timeout')`, `$failOnTimeout = true`

- [ ] **Step 1: Write the failing tests**

```php
it('runs a queued command and stores status, exit code, duration and output', function () {
    $run = app(CommandRunService::class)->queue('bgj:fixture', ['target' => 'x', 'dry-run' => true], bgEmployee('BGJ010'));
    $p = $run->fresh()->properties;
    expect($p['status'])->toBe('succeeded')->and($p['exit_code'])->toBe(0)
        ->and($p['duration_ms'])->toBeInt()->and($p['output'])->toContain('dry-run')
        ->and($run->causer_id)->not->toBeNull();
});

it('stores a non-zero exit as failed', function () {
    $run = app(CommandRunService::class)->queue('bgj:fixture', ['target' => 'x', 'chunk' => '13'], bgEmployee('BGJ011'));
    expect($run->fresh()->properties['status'])->toBe('failed')->and($run->fresh()->properties['exit_code'])->toBe(1);
});

it('keeps only the last 64 KB of output', function () { /* fixture variant echoing 100 KB; expect strlen(output) === 65536 and the last line kept */ });

it('stores an exception message as failed', function () { /* fixture throwing RuntimeException('boom'); expect status failed, output contains 'boom' */ });

it('skips when the same command is already running manually', function () {
    Cache::lock('command-run:bgj:fixture', 60)->get();
    $run = app(CommandRunService::class)->queue('bgj:fixture', ['target' => 'x'], bgEmployee('BGJ012'));
    expect($run->fresh()->properties['status'])->toBe('skipped');
});

it('skips when the scheduler holds the overlap lock', function () {
    $event = app(Schedule::class)->command('bgj:fixture x')->everyMinute()->withoutOverlapping();
    $event->mutex->create($event);
    $run = app(CommandRunService::class)->queueScheduled('bgj:fixture', bgEmployee('BGJ013'));
    expect($run->fresh()->properties['status'])->toBe('skipped')->and($event->mutex->exists($event))->toBeTrue();
});

it('refuses run now when the schedule gate says no', function () {
    app(Schedule::class)->command('bgj:fixture x')->daily()->when(fn () => false);
    app(CommandRunService::class)->queueScheduled('bgj:fixture', bgEmployee('BGJ014'));
})->throws(RuntimeException::class);

it('records a run even when the activity logger is disabled', function () {
    config(['activitylog.enabled' => false]);
    $run = app(CommandRunService::class)->queue('bgj:fixture', ['target' => 'x'], bgEmployee('BGJ015'));
    expect(ActivityLog::query()->where('log_name', 'background-commands')->count())->toBe(1);
});

it('reports a running entry past the ops timeout as lost', function () {
    $repo = app(CommandRunRepositoryInterface::class);
    $entry = $repo->create(['command' => 'bgj:fixture', 'status' => 'running', 'started_at' => now()->subSeconds(config('core.background_jobs.ops_timeout') + 301)->toIso8601String()], bgEmployee('BGJ016'));
    expect($repo->statusOf($entry))->toBe(CommandRunStatusEnum::Lost);
});
```

(Queue is `sync` in tests, so `queue()` runs the job inline.)

- [ ] **Step 2: Run to verify they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/BackgroundJobs/RunArtisanCommandTest.php`
Expected: FAIL (class not found).

- [ ] **Step 3: Implement enum, repository, service, job**

Job `handle()` order: mark `running` + `started_at` → take `Cache::lock("command-run:{$command}", ops_timeout)`, else `skipped` → if `scheduledEvent()` exists and has `withoutOverlapping`, `$event->mutex->create($event)`, else `skipped` (release the cache lock) → `Artisan::call($command, $parameters + ['--no-interaction' => true], $buffer = new BufferedOutput)` → store exit code, duration, `substr($buffer->fetch(), -65536)` → release both locks in `finally`. Exceptions are caught in `handle()` and stored as `failed` with the message. `failed(Throwable $e)` (timeouts) marks `failed` with `$e->getMessage()`. Repository writes go through `ActivityLog::query()->create([...])` so the logger's `enabled` flag doesn't apply.

- [ ] **Step 4: Run tests to verify they pass** (same command; expected PASS)

- [ ] **Step 5: Commit**

```bash
vendor/bin/pint --dirty
git add Modules/Core/app tests/Feature/Core/BackgroundJobs
git commit -m "feat(core): run module commands on the ops queue and keep their history"
```

---

### Task 5: Background Commands page, route, breadcrumb, menu

**Files:**
- Create: `Modules/Core/app/Livewire/BackgroundJobs/BackgroundCommands.php`
- Create: `Modules/Core/resources/views/livewire/background-jobs/background-commands.blade.php`
- Modify: `Modules/Core/routes/web.php` (inside the `dashboard/module-core` group: `Route::get('/background-commands', BackgroundCommands::class)->name('background-commands')->middleware('permission:core-background_jobs-view');`)
- Modify: `Modules/Core/routes/breadcrumbs.php` (parent `dashboard.module-core.index`, label `Background Commands`)
- Create: `Modules/Core/database/migrations/2026_11_28_090200_add_background_commands_menus.php` (copy `2026_11_27_090000_add_role_permission_holders_menu.php`, but with two rows under `core.masters`: `core.masters.background-commands` → page route, gate `core-background_jobs-view`, icon `fas fa-terminal`; `core.masters.horizon` → `horizon.index`, gate `core-background_jobs-run`, icon `fas fa-stream`, `open_in_new_tab = 1`)
- Test: `tests/Feature/Core/BackgroundJobs/BackgroundCommandsPageTest.php`

**Interfaces:**
- Consumes: `CommandCatalog` (Task 3), `CommandRunService`, `CommandRunRepositoryInterface`, `CommandRunStatusEnum` (Task 4), `ScheduledTasks::createForSchedule()->uniqueTasks()` (package: per task `name()`, `cronExpression()`, `nextRunAt()`, `lastRunStartedAt()`, `lastRunFinishedAt()`, `lastRunFailed()`, `lastRunFinishedTooLate()`, `isBeingMonitored()`).
- Produces: component state `public string $tab = 'scheduled'` (`scheduled|commands|history`), actions `runScheduled(string $name)`, `openRun(string $name)`, `queueRun()` (form state `public array $form`), `showRun(int $id)`, history filters `public ?string $command`, `public ?string $status`, `public ?string $from`, `public ?string $to`.

- [ ] **Step 1: Write the failing tests**

```php
it('needs the view permission for the page', function () {
    $this->actingAs(bgEmployee('BGJ020'))->get(route('dashboard.module-core.background-commands'))->assertForbidden();
});

it('needs the run permission to queue anything', function () {
    $viewer = bgEmployee('BGJ021', ['core-background_jobs-view']);
    Livewire::actingAs($viewer)->test(BackgroundCommands::class)
        ->call('openRun', 'bgj:fixture')->set('form', ['target' => 'x'])->call('queueRun')->assertForbidden();
    Livewire::actingAs($viewer)->test(BackgroundCommands::class)->call('runScheduled', 'bgj:fixture')->assertForbidden();
});

it('rejects a forged blocked option from the form', function () {
    config(['core.background_jobs.blocked_options' => ['bgj:fixture' => ['rollback']]]);
    Livewire::actingAs(bgEmployee('BGJ022', ['core-background_jobs-view', 'core-background_jobs-run']))
        ->test(BackgroundCommands::class)->call('openRun', 'bgj:fixture')
        ->set('form', ['target' => 'x', 'rollback' => true])->call('queueRun')->assertHasErrors();
    expect(ActivityLog::query()->where('log_name', 'background-commands')->count())->toBe(0);
});

it('ticks dry-run by default when the command has it', function () { /* openRun → assertSet('form.dry-run', true) */ });

it('disables run now with the reason when the schedule gate says no', function () { /* ->when(fn () => false) entry; see the reason text in the rendered row */ });

it('shows not synced for a scheduled entry with no monitor row', function () { /* scheduled entry, no sync; assertSee('Not synced') */ });

it('merges scheduled and manual runs in history, newest first', function () { /* one log item + one manual entry; assert order and trigger labels "schedule" / "manual" */ });

it('polls only while a visible run is queued or running', function () { /* assertSeeHtml('wire:poll') with a running entry; assertDontSeeHtml without */ });

it('runs the menu migration twice without duplicating rows', function () { /* run up() twice; two rows with those codes, each gated on its permission */ });
```

`bgEmployee(string $id, array $permissions = [])` is extended in `helpers.php` to grant permissions.

- [ ] **Step 2: Run to verify they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/BackgroundJobs/BackgroundCommandsPageTest.php`
Expected: FAIL.

- [ ] **Step 3: Implement the component and view**

Follow the design doc mock-up (section 5). Every action begins with `$this->authorize('core-background_jobs-run')`. Use Flux `tabs`, `table`, `modal`, `badge` (`CommandRunStatusEnum::badgeVariant()`), `x-ui::page.header`, `x-ui::drawer` for the run detail (parameters + output in a `<pre>`, escaped). For the run form: `--force` unticked with the note "Commands that ask for confirmation in production stop without it." History: take `page × 25` newest from each repository method, merge by time, slice the page (one user, small numbers). `wire:poll.5s` on the root only when a visible row's status `isActive()`. Header button "Open Queue (Horizon)" → `href="{{ route('horizon.index') }}" target="_blank"`, shown only `@can('core-background_jobs-run')`.

- [ ] **Step 4: Run tests to verify they pass** (same command; expected PASS)

- [ ] **Step 5: Run the whole folder, then the full suite**

Run: `php artisan test --parallel --processes=4 tests/Feature/Core/BackgroundJobs` → all PASS.
Run: `ACTIVITY_LOGGER_DB_CONNECTION= php artisan test --parallel --processes=4` → no new failures compared to `develop`.

- [ ] **Step 6: Look at it in the browser** (`composer run dev`, user with both permissions): three tabs render; run a real command with `--dry-run` (e.g. `finance:shipment:backfill --dry-run`) and see it go queued → running → succeeded with output; sidebar shows both rows; `/horizon` opens.

- [ ] **Step 7: Commit**

```bash
vendor/bin/pint --dirty
git add Modules/Core tests/Feature/Core/BackgroundJobs
git commit -m "feat(core): add the Background Commands page and its menu rows"
```
