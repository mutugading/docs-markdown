# TQM — BACKLOG (kasar, dipecah jadi task saat gerbang fase sebelumnya lolos)

Fase 2 sudah dipecah jadi task (TASKS.md, plan `plans/2026-12-15-fase-2-lab-shipment.md`).

## Fase 3 — Feedback & costing (PRD§F5, §F6; K3, K9)
- Q030 Feedback per item/varian (di `tqm_sample_shipment_item`, fase 2), status komersial, Redevelopment → request anak.
- Q031 Pengingat: sampel DESPATCHED > N hari tanpa feedback (N ditanyakan ke TQM), per marketing PIC.
- Q032 Ajukan Costing (TQ-06): panggil use case create CPR dalam satu transaksi, FK ke `cost_product_request`,
  idempoten, hanya pengisi feedback, hanya Approved.
  Peringatan kalau feedback berubah setelah CPR dibuat (F6.4).
- Q033 Frontend feedback + Ajukan Costing + status CPR.
- Q034 (koordinasi pemilik CPR, repo finance) Riwayat TQM tampil di CPR (F6.2) dan referensi balik (F6.3).

## Fase 4 — Laporan, deploy, cut-over (PRD§F7, §7)
- Q040 Laporan pipeline, funnel, lead time, backlog per divisi + export Excel.
- (Q041 dihapus: TQM ikut deploy finance, tidak ada infra baru. TQ-01.)
- Q042 Seed counter nomor dari Oracle (nomor terakhir per jenis tahun berjalan) + runbook cut-over.
- Q043 UAT bersama TQM, MKT, MB, dan Head of TQM, lalu go-live. Oracle TQM/TQM RND dibuat read-only.

## Temuan review fase 0 (2026-11-20)
Sudah beres di fase 1 (dicek 2026-12-15): clamp `page_size` (maks 100, `domain/tqmsample/repository.go`), rute
gateway HTTP TQM (`httpdelivery/gateway.go`), `customer_code` max 50, test IAM 000102 pakai `TEST_DB_*`.
Masih terbuka:
- Test peta permission hanya cek prefix `finance.tqmsample.`; tambahkan cek action per method (dikerjakan Q026).
- Migrasi down `20261212031114_create_tqm_sample_doc_counter` menghapus counter yang di-seed Oracle (Q042): catat di runbook cut-over.
- Di luar TQM: migrasi IAM 000089 (shade) down gagal karena urutan FK yang sama (hapus menu sebelum permission). Perbaikan kecil terpisah di `main`.
