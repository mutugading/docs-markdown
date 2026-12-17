# TQM — TASKS

Hanya berisi TODO/WIP/BLOCKED. Task DONE dipindah ke ARCHIVE.md sebagai satu baris.
Kolom **Model**: `opus` = Opus 5.5 · `sonnet` = Sonnet 5.5 · `haiku` = Haiku 5.5 (saran kalau dikerjakan dengan Claude Code).
**Ref** = bagian PRD/LEGACY/DECISIONS yang wajib dibaca (hanya itu). `PRD§F2` = `### F2.` di PRD.md.
**Dep** = task yang harus DONE dulu. **Repo** = repo yang disentuh (branch per fase, CONTEXT §5).
Status: `TODO` · `WIP` · `BLOCKED(alasan)`. **Review**: `wajib` / `opsional` (CONTEXT §6).
Fase 3–4 ada di BACKLOG.md dan dipecah jadi task saat gerbang fase sebelumnya lolos.

## Fase 1 — sisa gerbang G1 (kode sudah merged 2026-12-14)

### Q011 Pemetaan lookup final dari CSV usulan
Status: BLOCKED(menunggu TQM mengisi kolom `approved` di `tqm-lookup-proposal-2026-11-20.csv`) · Model: sonnet · Repo: backend · Dep: — · Review: opsional
Ref: TQ-07, LEGACY L6
- CLI `import-tqm-sample-master` sudah merged. Sisa: jalankan impor ke DB target, catat jumlah = Oracle, lalu muat
  pemetaan lookup yang disetujui TQM.
DoD: ACCEPTANCE 1.1 terisi.

### Q016 Demo fase 1 ke TQM
Status: TODO · Model: — · Repo: — · Dep: — · Review: —
Ref: USER-GUIDE.md
- Demo alur DRAFT → SUBMITTED → APPROVED/REJECTED → REVISE dengan user REQUESTER, OFFICER, APPROVER.
DoD: ACCEPTANCE 1.5 terisi (diverifikasi bersama TQM).

## Fase 2 — Lab trial, pengiriman, cetak
Plan: `plans/2026-12-15-fase-2-lab-shipment.md` (keputusan plan 1–10 bisa dibalik sebelum eksekusi).
Branch `feat/tqm-sample-lab` dari `main`. Urutan: Q026 → Q020 → Q021 → Q022 → Q027 → Q024 → Q023.

### Q023 Cetak dokumen (print-to-PDF)
Status: KODE SELESAI, menunggu persetujuan TQM (G2.2) · Model: sonnet · Repo: frontend · Dep: Q024 · Review: selesai
Commit frontend `b652599` (4 halaman print + tombol Cetak), `27b6704` (fix CSS print kosong), `5000feb` (minor: tanggal, pemisah ribuan uang, judul PDF per dokumen, tes label), `4170f0a` (A4 lewat named page di body), `7e4ed9c` (tanggal surat trial id-ID, loading.tsx rute print). Rute `/tqm/sample/print/{request,lab-trial,advice,label}/<request_id>` (lab-trial `?trial=<id>`, default trial terakhir). Cek Chrome: 4 halaman tampil benar; PDF headless = A4, hanya isi dokumen, 200 baris → 5 halaman tanpa baris hilang.
Ref: PRD§F4.3, LEGACY L2 (CDM001–009), L3 (TQMRND01/02); plan Task 7
- Minta contoh cetakan legacy ke TQM sekarang; layout final setelah disetujui.
DoD: 4 dokumen tercetak rapi di A4, ACCEPTANCE 2.2 setelah TQM setuju.
