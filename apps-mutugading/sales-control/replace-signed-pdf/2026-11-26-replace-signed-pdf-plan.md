# Replace the Signed PDF Before Approval: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** While a Price Exception or Min Price request is Signed, the Signer can upload a new PDF that replaces the current one, and the old file is kept.

**Architecture:** One guard change in `ApprovalDocumentService::attach()`. For a replacement, the file is stored under a new, timestamped name. The model's existing activity log records the path and hash change. Both approval pages show the upload in their Signed-mode modal and store it on save.

**Tech Stack:** Laravel 12, Livewire 3, Pest 4 (SQLite), `Storage::fake`.

**Spec:** `.docs-me/superpowers/sales-control/2026-11-26-replace-signed-pdf-design.md`

## Global Constraints

- Approved, Rejected, Cancelled and Void requests still refuse uploads.
- The original signed file is never overwritten or deleted.
- The request stays Signed, and the board fields, `scar_sign_uid` and `scar_sign_dt` are unchanged.
- Same permission as signing: `finance-sales_control_price_exception-sign` on Price Exception; the existing sign permission on Min Price.
- Tests: `php artisan test --parallel --processes=4 <path>`.

## Review Focus

- Two replacements in the same second: names must not collide. Use `YmdHis` + a short random suffix.
- An Approved request: must still refuse (test below).
- The Signer picks a file and also edits board fields, then saves: both must be stored.
- Activity log: the path/hash change must be logged. If `scar_attach_hash` is not in the model's logged attributes, add it.
- Hash check after a replacement: `verify()` must return true for the new file.

---

### Task 1: Service allows replacing on Signed, keeping the old file

**Files:**
- Modify: `Modules/Finance/app/Services/Transaction/SalesControl/ApprovalDocumentService.php` (`attach()`, ~line 117-147)
- Modify (only if the log test fails): `Modules/Finance/app/Models/MgtHris/Transaction/SalesControl/SalesCtlApprRequest.php` (logged attributes)
- Test: `tests/Feature/Finance/SalesControl/SignedStageTest.php` (replace the test at line 244)

**Interfaces:**
- Produces: `attach(int $sysId, UploadedFile $file): SalesCtlApprRequest`. The signature is unchanged; it now accepts Signed.

- [ ] **Step 1: Replace the test at line 244 with three tests**

```php
it('lets the signer replace the PDF of a signed request and keeps the old file', function () {
    Storage::fake(config('finance.sales_control.attachment.disk', 'minio_private'));
    $disk = Storage::disk(config('finance.sales_control.attachment.disk', 'minio_private'));
    $disk->put('sales-control/1/scan.pdf', 'original');
    $this->actingAs(salesControlUser());
    signedPriceList();

    $request = app(ApprovalDocumentService::class)
        ->attach(1, UploadedFile::fake()->createWithContent('extra.pdf', 'with extra pages'));

    expect($request->scar_status)->toBe(Status::Signed)
        ->and($request->scar_attach_path)->not->toBe('sales-control/1/scan.pdf')
        ->and($request->scar_attach_hash)->toBe(hash('sha256', 'with extra pages'))
        ->and($request->scar_sign_uid)->toBe('0002')
        ->and($disk->get('sales-control/1/scan.pdf'))->toBe('original')
        ->and(app(ApprovalDocumentService::class)->verify($request))->toBeTrue()
        ->and(ActivityLog::query()->where('subject_id', 1)
            ->where('properties', 'like', '%sales-control/1/scan.pdf%')->exists())->toBeTrue();
});

it('gives two replacements of the same request different file names', function () {
    // attach twice in a row → the two paths differ and both files exist
});

it('refuses to replace the document of an approved request', function () {
    // priceListOn(Status::Approved, ['scar_attach_path' => 'sales-control/1/scan.pdf'])
    // attach(...) throws ValidationException 'cannot be replaced'; path unchanged
});
```

Use `Modules\Core\Models\MgtHris\Master\Logs\ActivityLog` (never Spatie's `Activity`).

- [ ] **Step 2: Run the tests and confirm they fail**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/SalesControl/SignedStageTest.php`
Expected: the replacement and same-second tests FAIL with "already recorded … cannot be replaced". The Approved test passes already.

- [ ] **Step 3: Change `attach()`**

- Guard: block only `Approved` for signature types (drop `Signed` from the list). Keep the message ending in "cannot be replaced".
- Name: when `scar_status === Signed`, store as `{req_no}-r{revision}-{YmdHis}-{Str::random(4)}.{ext}`. Otherwise keep the current name.
- Update the class/method docblock: "replaceable until approved; the old file is kept".

- [ ] **Step 4: Run the tests and confirm they pass; also run the whole folder**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/SalesControl`
Expected: PASS. If the activity log check fails, add `scar_attach_path`/`scar_attach_hash` to the model's logged attributes and rerun.

- [ ] **Step 5: Commit**

```bash
git add Modules/Finance/app/Services/Transaction/SalesControl/ApprovalDocumentService.php tests/Feature/Finance/SalesControl/SignedStageTest.php
git commit -m "feat(finance): let the signer replace a signed sales control PDF before approval"
```

### Task 2: Upload field in the Signed-mode modal on both pages

**Files:**
- Modify: `Modules/Finance/app/Livewire/Transaction/SalesControl/PriceExceptionApproval.php` (`sign()`, ~line 190-215)
- Modify: `Modules/Finance/app/Livewire/Master/SalesControl/MinPriceApprovalManager.php` (`sign()`, ~line 197-245)
- Modify: `Modules/Finance/resources/views/livewire/transaction/sales-control/price-exception-approval.blade.php` (~line 223-256)
- Modify: `Modules/Finance/resources/views/livewire/master/sales-control/min-price-approval-manager.blade.php` (~line 235-268)
- Test: `tests/Feature/Finance/SalesControl/PriceExceptionApprovalScreenTest.php`

**Interfaces:**
- Consumes: `ApprovalDocumentService::attach()` from Task 1.

- [ ] **Step 1: Write the failing screen test**

```php
it('stores a replacement PDF when saving the board document of a signed request', function () {
    // Storage::fake; signed price-exception request (salesControlRequest + salesControlSignedFields);
    // Livewire::actingAs(user with -sign)->test(PriceExceptionApproval::class)
    //   ->call('openSign', 1)->set('uploadFile', UploadedFile::fake()->createWithContent('x.pdf', 'new'))
    //   ->call('sign')->assertHasNoErrors();
    // expect(SalesCtlApprRequest::find(1)->scar_attach_hash)->toBe(hash('sha256', 'new'))
    //   ->and(SalesCtlApprRequest::find(1)->scar_status)->toBe(Status::Signed);
});
```

- [ ] **Step 2: Run it and confirm it fails** (the hash is unchanged)

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/SalesControl/PriceExceptionApprovalScreenTest.php`

- [ ] **Step 3: Change `sign()` on both components**

Move the "store an unstored upload first" block above the `if ($this->editingSigned)` branch so both branches use it.

- [ ] **Step 4: Change both blades**

- Show the scan field in both modes (remove `@unless ($editingSigned)`). In Signed mode, drop `required-label`, label it "Replace Signed Document", and add the helper line: "Optional. Replaces the current PDF; the old file is kept."
- Signed-mode description: "Correct the board document fields, or upload a fuller PDF if the approver asked for more pages."

- [ ] **Step 5: Run the folder; pint; commit**

Run: `php artisan test --parallel --processes=4 tests/Feature/Finance/SalesControl && vendor/bin/pint --dirty`
Expected: PASS, and pint reports no changes left.

```bash
git add Modules/Finance/app/Livewire Modules/Finance/resources/views/livewire tests/Feature/Finance/SalesControl/PriceExceptionApprovalScreenTest.php
git commit -m "feat(finance): upload a replacement PDF from the signed board document modal"
```
