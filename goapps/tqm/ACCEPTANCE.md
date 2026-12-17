# TQM — ACCEPTANCE (gerbang per fase)

Fase berikutnya **tidak dimulai** sebelum semua kotak di fase ini terisi bukti (ID task + berkas
laporan/perintah, atau "diverifikasi bersama <siapa>"). Tidak ada SHA.

## G0 — Fondasi
| # | Kriteria | Rujukan | Bukti | Tgl |
|---|---|---|---|---|
| 0.1 | TQ-01..TQ-07 ACCEPTED, akun Oracle tercatat, branch `feat/tqm` dari `main` di setiap repo | Q000 | TQ-01..07 ACCEPTED + akun Oracle MGTDAT, diverifikasi bersama pemilik proyek. Branch dari `main` di backend/frontend/proto, di-push dan di-merge ke `main` (proto #113, backend #350, frontend #204) | 2026-12-14 |
| 0.2 | Modul `tqmsample` terdaftar di finance, migrasi up/down/up OK, CI hijau | Q001 | Q001: `TqmSampleMasterService` + `TqmSampleRequestService` terdaftar, health SERVING (`TestTqmSampleHealth`); migrasi finance 000612 `tqm_sample_doc_counter` up/down/up (integration test + DB scratch); `make test` finance hijau lokal; CI hijau saat merge backend #350 | 2026-12-14 |
| 0.3 | Proto `finance/v1/tqm_sample_*` lint + breaking hijau, kode gen ada di backend & frontend | Q002 | Q002: `buf lint` + `make breaking` (vs GitHub main) hijau; gen Go di `goapps-backend/gen/finance/v1/tqm_sample_*`, TS di `goapps-frontend/src/types/generated/finance/v1/tqm_sample_*` | 2026-11-20 |
| 0.4 | Role/menu/permission TQM Sample tampil sesuai role | Q003 | Q003: integration test `TestTqmSample102` (`MenuRepository.GetTreeForUser`): user `TQM_SAMPLE_REQUESTER` mendapat TQM → Sample → {Master, Permintaan}, user tanpa role tidak dapat menu; `request.approve` hanya APPROVER + SUPER_ADMIN. Belum dicek di browser | 2026-11-20 |
| 0.5 | Master customer finance tersinkron dari Oracle, MANUAL tidak tertimpa | Q004 | Q004: sync dari Oracle MGTDAT (koneksi `oracle:` BI ETL) ke DB scratch: aktif 1389 = Oracle 1389, total 1999 = 1999, sync kedua 0 insert/0 update; test `DoesNotOverwriteManual`, `FrozenDeactivates`, `Idempotent` hijau; migrasi 000613 + IAM 000103 up/down/up | 2026-11-20 |

## G1 — Master data & Development Request
| # | Kriteria | Rujukan | Bukti | Tgl |
|---|---|---|---|---|
| 1.1 | Master data terisi dari Oracle (jumlah = Oracle), pemetaan lookup disetujui TQM | Q010, Q011 | **Terbuka.** Q010 + CLI Q011 merged (backend #350). CSV usulan `tqm-lookup-proposal-2026-11-20.csv` (721 baris) diserahkan, kolom `approved` masih kosong. Belum ada bukti jumlah impor = Oracle | |
| 1.2 | Penomoran unik di bawah beban konkuren, format sesuai K5 | Q012 | Q012: `TestTqmSampleNumbering_Concurrent` (50 submit paralel → `MGT-PD-001…025/2026` + `SMA-001…025/2026`, tanpa celah/duplikat; submit gagal setelah `NextNo` tidak memakai nomor; 2026-12-31 23:30 UTC → `/2027`, `period_key=2027`); `TestFormatRequestNo`; UNIQUE `request_no` di migrasi 000615 (up/down/up testcontainer + DB scratch) | 2026-11-26 |
| 1.3 | State machine teruji per role, revise menyimpan snapshot, link COLOR→SAMPLE tervalidasi | Q012 | Q012: `TestTransition_Table` (semua aksi × status × 7 aktor); `TestTqmSampleTransition_Race` (approve vs reject paralel → tepat satu menang, terbukti gagal tanpa `FOR UPDATE`); `TestTqmSampleRevise_KeepsNumber` (snapshot rev 0 APPROVED, rev 1 DRAFT, approver kosong, nomor & counter tetap); `TestTqmSampleCreate_SourceRules` + `_Customer` + `TestTqmSampleList_Visibility`. Approve diuji lewat domain (RPC di Q013) | 2026-11-26 |
| 1.4 | Approve/reject hanya oleh Head of TQM | Q013 | Q013: `TestTqmSampleApprove`, `TestTqmSampleReject` (alasan kosong → 400), `TestTqmSampleApproveReviseApproveAgain` (kunci idempotensi `…:0` dan `…:1`), `TestTqmSampleApproveOwnRequestForbidden` (pemilik tidak bisa approve → 403), `TestTqmSampleApproveNeedsPermission` (tanpa `request.approve` → PermissionDenied), `TestTqmSampleNotifierErrorDoesNotFailRPC`; notifier `TestTqmSampleNotifier_*`; `TestTqmSample102` lewat TEST_DB_* standar | 2026-11-26 |
| 1.5 | Demo alur fase 1 di browser disetujui user/TQM | Q014, Q015 | **Terbuka.** Halaman merged (frontend #204), panduan di `USER-GUIDE.md`; demo ke TQM belum | |

## G2 — Lab trial, pengiriman, cetak
| # | Kriteria | Rujukan | Bukti | Tgl |
|---|---|---|---|---|
| 2.1 | User MB menyelesaikan lab trial sendiri; COLOR dan SAMPLE sampai DESPATCHED | Q020, Q022, Q024 | | |
| 2.2 | Cetakan PDF disetujui TQM | Q023 | | |

## G3 — Feedback & costing
| # | Kriteria | Rujukan | Bukti | Tgl |
|---|---|---|---|---|
| 3.1 | Ajukan Costing membuat CPR terisi benar, idempoten, hanya pengisi feedback Approved | Q032 | | |

## G4 — Go-live
| # | Kriteria | Rujukan | Bukti | Tgl |
|---|---|---|---|---|
| 4.1 | Counter di-seed = nomor terakhir Oracle + 1, tidak ada bentrok | Q042 | | |
| 4.2 | UAT ditandatangani, Oracle TQM read-only | Q043 | | |
