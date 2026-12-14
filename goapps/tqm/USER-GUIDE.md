# Panduan Pengguna — TQM Sample

Panduan ini untuk pengguna aplikasi (marketing, staf TQM, Head of TQM, admin master data). Isinya
mengikuti fitur yang **sudah tersedia di Fase 1**: master data dan permintaan (request) COLOR/SAMPLE
sampai tahap persetujuan. Lab trial, pengiriman, feedback, dan Ajukan Costing menyusul di fase berikutnya
(lihat [Belum tersedia](#belum-tersedia)).

Menu: **TQM → Sample → Master** dan **TQM → Sample → Permintaan**.

## 1. Peran

Menu dan tombol yang muncul mengikuti role Anda. Kalau tombol yang Anda perlukan tidak muncul, minta admin
IAM menambahkan role-nya.

| Role | Yang bisa dilakukan |
|---|---|
| `TQM_SAMPLE_REQUESTER` (marketing) | buat, edit, submit, revise, cancel, dan duplicate **permintaan milik sendiri** |
| `TQM_SAMPLE_OFFICER` (TQM/TWT/TFO) | semua hak requester untuk **semua** permintaan |
| `TQM_SAMPLE_APPROVER` (Head of TQM) | approve atau reject permintaan berstatus SUBMITTED. Tidak bisa menyetujui permintaannya sendiri |
| `TQM_SAMPLE_ADMIN` | kelola master data (lookup, base color, color, supplier) |
| `TQM_SAMPLE_LAB`, `TQM_SAMPLE_DESPATCH` | belum punya fungsi di Fase 1 |

## 2. Alur status

```
DRAFT ──Submit──▶ SUBMITTED ──Approve──▶ APPROVED
  ▲                   │
  │                   └──Reject──▶ REJECTED
  └──────Revise────── (dari SUBMITTED / APPROVED / REJECTED, revisi +1)

Cancel: dari DRAFT, SUBMITTED, APPROVED, atau REJECTED ──▶ CANCELLED (final)
```

| Aksi | Dari status | Siapa | Catatan |
|---|---|---|---|
| **Edit** | DRAFT | pemilik (requester) atau officer | hanya draft yang bisa diubah |
| **Submit** | DRAFT | pemilik atau officer | nomor dokumen dibuat sistem saat submit pertama |
| **Approve** | SUBMITTED | approver (bukan pemilik) | catatan opsional |
| **Reject** | SUBMITTED | approver (bukan pemilik) | **alasan wajib** |
| **Revise** | SUBMITTED, APPROVED, REJECTED | pemilik atau officer | kembali ke DRAFT dengan revisi +1. Versi sebelumnya disimpan di riwayat. Nomor tetap sama |
| **Cancel request** | DRAFT, SUBMITTED, APPROVED, REJECTED | pemilik atau officer | **alasan wajib**. Tidak bisa dibatalkan. Nomor yang sudah terbit tidak dipakai ulang |
| **Duplicate** | status apa pun | requester atau officer | membuat DRAFT baru (belum bernomor) berisi salinan data |

Requester mendapat notifikasi di GoApps ketika permintaannya di-approve atau di-reject. Notifikasi itu
membuka halaman permintaan yang bersangkutan.

## 3. Nomor dokumen

Nomor dibuat sistem, tidak bisa diketik atau diubah:

- COLOR: `MGT-PD-NNN/YYYY`, contoh `MGT-PD-012/2026`
- SAMPLE: `SMA-NNN/YYYY`, contoh `SMA-045/2026`

Draft belum punya nomor dan tampil sebagai `Draft #<id>` di daftar. Nomor terbit saat **Submit** pertama.
Revise tidak mengganti nomor.

## 4. Membuat permintaan

1. Buka **TQM → Sample → Permintaan**.
2. Klik **New Color request** (pengembangan warna) atau **New Sample request** (Sample Market Advice).
3. Isi **Customer** (wajib). Pilih dari master customer. Kalau customer belum ada, ketik namanya dan
   permintaan akan ditandai **(prospect)**.
4. Isi form sesuai tipe (bagian 4a/4b), lalu klik **Save draft**.
5. Periksa di halaman detail, lalu klik **Submit** untuk mengirim ke Head of TQM.

### 4a. COLOR request

- **Product**, **Sample form** (pilihan dari lookup), **Priority** (teks bebas).
- **Shade**: pilih dari master shade, atau ketik **Shade code/name** sendiri kalau shade belum ada di master.
  Mengetik manual melepas pilihan dari master.
- **Specification**: kolom **Customer** dan **MGT** berdampingan untuk Polymer, Luster, Cross section,
  Fastness, End use, Matching, Light source (pilihan dari lookup), serta Denier/filament dan Dosing (teks bebas).
- **Customer reference**, **Potential**, **Notes**.

### 4b. SAMPLE request (Sample Advice)

- Header: Department, Agent, Contact person, Country, **Send reason** (lookup), **Currency**
  (default USD), Ship address, Remarks.
- Biaya: Insurance cost, Domestic cost, Estimated selling price. **Total invoice dihitung sistem saat simpan.**
- **Items** (maksimal 200): Product name, Denier, Filament, HS code, Qty + Qty UoM, Price, Net weight (kg),
  Shade, Item notes. Klik **Technical properties** untuk mengisi properti benang (BWS, elongation,
  tenacity, twist, OPU, dst.).
- Format angka: maksimal 12 digit, titik sebagai pemisah desimal, maksimal 6 angka di belakang koma.
  Contoh `1.5` benar, `1.` dan `1,5` salah. Kolom yang salah diberi tanda merah dan draft tidak bisa disimpan.

### 4c. SAMPLE dari COLOR

Pada COLOR yang sudah **APPROVED**, klik **Buat SAMPLE dari COLOR**. Form SAMPLE baru terisi customer,
serta produk dan shade pada item pertama. SAMPLE tersebut tertaut ke COLOR asalnya.

## 5. Daftar dan detail permintaan

- **Filter**: pencarian (nomor, customer, produk), Type, Status, rentang tanggal dibuat. Kolom bisa diurutkan.
- **Halaman detail** menampilkan isi permintaan, tombol aksi yang boleh Anda jalankan, dan panel **History**
  (siapa melakukan aksi apa, kapan, dengan catatan/alasan).
- Kalau permintaan sudah diubah orang lain saat Anda menekan tombol (mis. sudah di-approve), aksi Anda
  ditolak dan halaman memuat ulang status terbaru. Periksa lagi sebelum mengulang.
- Saat Submit dan Duplicate, sistem memeriksa ulang data terhadap master yang berlaku. Kalau customer,
  lookup, atau mata uang yang dipakai sudah dinonaktifkan, perbaiki dulu draftnya.

## 6. Master data (admin)

Menu **TQM → Sample → Master**, empat tab:

| Tab | Isi | Catatan |
|---|---|---|
| **Lookup** | pilihan dropdown per kategori (sample form, polymer, luster, send reason, dst.) | kategori **CURRENCY** disinkron dari Oracle dan hanya bisa dibaca |
| **Base Color** | kode dan nama warna dasar | kode base color menjadi prefix kode color dan tidak bisa diubah. Base color nonaktif tidak bisa dipakai untuk color baru |
| **Color** | warna di bawah base color | kode color dibuat sistem: kode base + 3 digit urut |
| **Supplier** | MGT Masterbatch dan supplier eksternal | dipakai lab trial (fase berikutnya) |

Data tidak dihapus, melainkan **dinonaktifkan**. Data nonaktif tidak muncul sebagai pilihan baru, tapi
permintaan lama yang memakainya tetap tampil.

**Import Excel**: klik Import, unduh template, isi, lalu unggah. Pilih perlakuan untuk data duplikat:
*Skip* (abaikan), *Update* (timpa), atau *Error* (gagalkan). Import bersifat semua-atau-tidak-sama-sekali
per file: satu baris salah membatalkan seluruh file, dan daftar error per baris ditampilkan. Untuk Color,
jangan isi kode color karena dibuat sistem. **Export** mengunduh data sesuai filter yang aktif.

## Belum tersedia

Menyusul di fase berikutnya (PRD §4, §F3–F7):
- Lab trial oleh Masterbatch, hasil per varian OK/NOT OK
- Kirim sampel dan despatch, cetak dokumen PDF
- Feedback customer, Redevelopment sebagai permintaan turunan
- **Ajukan Costing** ke Cost Product Request dari feedback Approved
- Laporan pipeline, funnel, dan lead time
