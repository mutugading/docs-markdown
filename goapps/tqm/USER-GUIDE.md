# Panduan Pengguna — TQM Sample

Panduan ini untuk pengguna aplikasi: marketing, staf TQM, Head of TQM, Masterbatch (MB), bagian despatch,
dan admin master data. Isinya mengikuti fitur yang sudah dibangun:

- **Fase 1:** master data, permintaan (request) COLOR/SAMPLE, dan persetujuan.
- **Fase 2:** lab trial oleh MB/supplier, pengiriman sampel, despatch, lampiran, dan cetak dokumen. Fase ini
  sudah diuji di browser (2026-12-17) tetapi **belum dirilis ke production**. Tata letak cetakan masih menunggu
  persetujuan TQM.

Feedback customer dan Ajukan Costing menyusul (lihat [Belum tersedia](#belum-tersedia)).

Menu: **TQM → Sample → Master**, **Permintaan**, **Lab Trial**, dan **Pengiriman**.

## 1. Peran

Menu dan tombol yang muncul mengikuti role Anda. Kalau tombol yang Anda perlukan tidak muncul, minta admin
IAM menambahkan role-nya.

| Role | Yang bisa dilakukan | Menu |
|---|---|---|
| `TQM_SAMPLE_REQUESTER` (marketing) | buat, edit, submit, revise, cancel, dan duplicate **permintaan milik sendiri**. Buat SAMPLE dari COLOR. Lihat lab trial dan pengiriman. Unggah lampiran | Master, Permintaan, Lab Trial, Pengiriman |
| `TQM_SAMPLE_OFFICER` (TQM/TWT/TFO) | semua hak requester untuk **semua** permintaan. Kirim ke lab, kerjakan trial (internal maupun eksternal), siapkan pengiriman, despatch | Master, Permintaan, Lab Trial, Pengiriman |
| `TQM_SAMPLE_APPROVER` (Head of TQM) | approve atau reject permintaan berstatus SUBMITTED, kecuali permintaannya sendiri. Lihat lab trial, pengiriman, dan master. Unggah lampiran | Master, Permintaan, Lab Trial, Pengiriman |
| `TQM_SAMPLE_LAB` (Masterbatch) | terima trial, isi hasil per varian, selesaikan trial. **Hanya trial ke supplier internal** (MB). Unggah lampiran | Master, Permintaan, Lab Trial |
| `TQM_SAMPLE_DESPATCH` | despatch pengiriman yang sudah siap kirim | Master, Permintaan, Pengiriman |
| `TQM_SAMPLE_ADMIN` | kelola master data (lookup, base color, color, supplier) | Master |

Semua role yang punya akses ke menu Permintaan bisa **melihat** semua permintaan. Hanya pemilik atau officer
yang bisa mengubahnya.

### Menemukan pekerjaan Anda

Notifikasi hanya dikirim ke **pemilik permintaan** (bagian 2). Role lain tidak diberi tahu saat ada pekerjaan
baru, jadi buka daftar berikut secara rutin:

| Role | Pekerjaan yang menunggu | Buka |
|---|---|---|
| Approver | permintaan yang perlu di-approve atau di-reject | **Permintaan**, filter Status = *Submitted* |
| Officer | permintaan yang siap dikirim ke lab | **Permintaan**, filter Status = *Approved* (COLOR) |
| Officer | hasil lab yang siap dikirim | **Permintaan**, filter Status = *Result* (COLOR) atau *Approved* (SAMPLE) |
| LAB (MB) | trial yang perlu diterima atau dikerjakan | **Lab Trial**, filter status *Dikirim* atau *Diterima* |
| Despatch | pengiriman yang siap di-despatch | **Pengiriman** (default menampilkan *Siap kirim*) |

## 2. Alur status

```
DRAFT ──Submit──▶ SUBMITTED ──Approve──▶ APPROVED
  ▲                   │                     │
  │                   └──Reject──▶ REJECTED │
  └──Revise── (dari SUBMITTED / APPROVED / REJECTED, revisi +1)
                                            │
   COLOR:  APPROVED ──Kirim ke lab──▶ LAB TRIAL ──Selesaikan trial──▶ RESULT ──Siapkan pengiriman──┐
                                         ▲                              │                         │
                                         └──── Kirim ke lab (trial ulang)┘                         │
   SAMPLE: APPROVED ──Siapkan pengiriman──────────────────────────────────────────────────────────┤
                                                                                                  ▼
                                                              READY TO SEND ──Despatch──▶ DESPATCHED

Cancel: dari DRAFT, SUBMITTED, APPROVED, REJECTED, LAB TRIAL, RESULT, atau READY TO SEND ──▶ CANCELLED (final)
```

Filter Status di daftar juga menampilkan *Feedback* dan *Closed*. Keduanya untuk fase berikutnya (lihat
[Belum tersedia](#belum-tersedia)) dan saat ini belum dipakai.

| Aksi | Dari status | Siapa | Catatan |
|---|---|---|---|
| **Edit** | DRAFT | pemilik (requester) atau officer | hanya draft yang bisa diubah |
| **Submit** | DRAFT | pemilik atau officer | nomor dokumen dibuat sistem saat submit pertama |
| **Approve** | SUBMITTED | approver (bukan pemilik) | catatan opsional |
| **Reject** | SUBMITTED | approver (bukan pemilik) | **alasan wajib** |
| **Revise** | SUBMITTED, APPROVED, REJECTED | pemilik atau officer | kembali ke DRAFT dengan revisi +1. Nomor tetap sama. History mencatat revisinya, dan sistem menyimpan isi versi sebelumnya, tetapi isi itu belum bisa dibuka dari layar. **Tidak tersedia lagi setelah permintaan dikirim ke lab** |
| **Kirim ke lab** | APPROVED, RESULT (hanya COLOR) | officer | bagian 5 |
| **Terima trial**, **Simpan hasil**, **Selesaikan trial** | LAB TRIAL | LAB (trial internal) atau officer | bagian 5 |
| **Siapkan pengiriman** | COLOR: RESULT. SAMPLE: APPROVED | officer | bagian 6 |
| **Despatch** | READY TO SEND | despatch atau officer | bagian 6 |
| **Cancel request** | semua status sebelum DESPATCHED, kecuali CANCELLED | pemilik atau officer | **alasan wajib**. Tidak bisa dibatalkan. Nomor yang sudah terbit tidak dipakai ulang. Trial yang masih terbuka ikut dibatalkan |
| **Duplicate** | status apa pun | requester atau officer | membuat DRAFT baru (belum bernomor) berisi salinan data, milik Anda. Halaman tetap di permintaan asal; cari salinannya di daftar sebagai `Draft #<id>` (paling atas, urutan terbaru) |

Pemilik permintaan mendapat notifikasi di GoApps saat permintaannya di-approve atau di-reject, saat hasil lab
selesai (*Lab result ready*), dan saat sampel di-despatch (*Sample despatched*). Notifikasi membuka halaman
permintaan yang bersangkutan.

## 3. Nomor dokumen

Nomor dibuat sistem, tidak bisa diketik atau diubah:

| Dokumen | Format | Contoh | Terbit saat |
|---|---|---|---|
| Permintaan COLOR | `MGT-PD-NNN/YYYY` | `MGT-PD-012/2026` | Submit pertama |
| Permintaan SAMPLE | `SMA-NNN/YYYY` | `SMA-045/2026` | Submit pertama |
| Trial ke lab (surat ke supplier) | `TQM/NNN/<bulan romawi>/YYYY` | `TQM/003/XII/2026` | Kirim ke lab |
| Terima hasil lab | `TQM/NNN/<bulan romawi>/YYYY` | `TQM/003/XII/2026` | Selesaikan trial |
| Pengiriman COLOR ke marketing | `TQM/NNN/<bulan romawi>/YYYY` | `TQM/003/XII/2026` | Siapkan pengiriman |

- Draft belum punya nomor dan tampil sebagai `Draft #<id>` di daftar. Revise tidak mengganti nomor.
- Tiga jenis nomor `TQM/...` punya urutan **sendiri-sendiri**, jadi nomor trial, nomor terima, dan nomor
  pengiriman bisa sama persis (contoh di atas). Lihat label di depannya untuk membedakan: *Terima:* untuk
  nomor terima, kolom *No trial* atau *No pengiriman* untuk yang lain.
- Bulan dan tahun mengikuti tanggal WIB.
- Pengiriman SAMPLE tidak punya nomor sendiri, tetapi memakai nomor `SMA-...` permintaannya.

## 4. Membuat permintaan

1. Buka **TQM → Sample → Permintaan**.
2. Klik **New Color request** (pengembangan warna) atau **New Sample request** (Sample Market Advice).
3. Isi **Customer** (wajib). Ketik sebagian nama atau kode, lalu pilih dari master customer. Kalau customer
   belum ada, pilih *Use "…" as prospect* dan permintaan akan ditandai **(prospect)**.
4. Isi form sesuai tipe (bagian 4a/4b), lalu klik **Save draft**.
5. Periksa di halaman detail, lalu klik **Submit** untuk mengirim ke Head of TQM.

Pilihan dropdown (Sample form, Polymer, Luster, Send reason, dll.) dan daftar shade berasal dari master data
(bagian 10). Kalau sebuah dropdown hanya berisi `-` atau shade tidak ditemukan, berarti master-nya belum diisi.
Minta admin TQM mengisinya, atau ketik shade secara manual (bagian 4a).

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
- Biaya: Insurance cost, Domestic cost, Estimated selling price.
- **Total invoice** dihitung sistem saat simpan, yaitu jumlah *Qty × Price* semua item (dibulatkan sesuai
  desimal mata uang). Insurance dan domestic cost tidak ikut dijumlahkan.
- **Items** (maksimal 200): Product name, Denier, Filament, HS code, Qty + Qty UoM, Price, Net weight (kg),
  Shade, Item notes. Klik **Technical properties** untuk mengisi properti benang (BWS, contraction,
  elongation, entanglement, fiber shrinkage, knot retention 1st/2nd, modulus, OPU, paper tube, stability,
  tenacity, torque, total recovery, twist direction, twist per m).

### 4c. Format angka

Berlaku untuk semua kolom angka (biaya, harga, qty, berat, POY, tarif):

- Maksimal 12 digit di depan koma dan 6 angka di belakang koma. Digit berlebih **dibuang tanpa peringatan**
  (mengetik `12345678901234.1234567` menjadi `123456789012.123456`), jadi periksa lagi angka yang panjang.
- **Pakai titik sebagai pemisah desimal.** Tombol koma diabaikan, jadi mengetik `1,5` menghasilkan `15`.
  Periksa angka di kolom sebelum menyimpan.
- Angka yang berakhir dengan titik (`1.`) ditandai merah dan form tidak bisa disimpan sampai diperbaiki. Pesan
  penjelasannya baru muncul setelah Anda klik **Save draft**.

### 4d. SAMPLE dari COLOR

Ada dua cara:

- **Dari COLOR yang APPROVED:** klik **Buat SAMPLE dari COLOR**. Form SAMPLE baru terbuka dengan customer
  yang sudah terisi. Lengkapi lalu simpan.
- **Dari varian lab yang OK** (setelah trial selesai, bagian 5): klik **Buat SAMPLE** di baris varian. Sistem
  langsung membuat DRAFT SAMPLE dengan customer dari COLOR, serta produk dan shade varian di item pertama.
  Lengkapi draft itu lalu submit seperti biasa. Setiap klik membuat draft baru.

Requester mana pun (tidak harus pemilik COLOR) atau officer boleh membuat SAMPLE dari COLOR atau varian
milik orang lain. SAMPLE baru menjadi milik orang yang membuatnya.

Tautan ke COLOR asal tercatat di History SAMPLE sebagai `from color request <id>`. `<id>` adalah ID internal
permintaan COLOR (angka di URL `/tqm/sample/requests/<id>`), bukan nomor `MGT-PD-...`.

## 5. Lab trial (khusus COLOR)

**Kirim ke lab** (officer, COLOR berstatus APPROVED):

1. Di halaman detail permintaan, bagian **Lab trial**, klik **Kirim ke lab**.
2. Pilih **Supplier** (wajib): *MB Lab Internal (internal)* atau supplier eksternal. Isi Ref name, Ref code,
   Matching product (terisi dari Product), POY (kg), dan Qty bobbin.
3. Klik **Kirim**. Nomor trial terbit, trial berstatus *Sent*, dan permintaan pindah ke LAB TRIAL.
   **Cetak surat** mencetak surat trial untuk supplier.

Satu permintaan hanya boleh punya satu trial terbuka.

**Siapa mengerjakan trial:** trial ke supplier **internal** dikerjakan user MB (role LAB) atau officer. Trial ke
supplier **eksternal** hanya dikerjakan officer. User MB hanya melihat trial internal, baik di menu
**Lab Trial** maupun di halaman permintaan.

**Mengerjakan trial** (user MB atau officer):

1. Buka **TQM → Sample → Lab Trial**. Daftar bisa difilter per status. Klik nomor request atau ikon
   *Buka request*.
2. Klik **Terima trial**. Status trial menjadi *Accepted* dan tabel varian terbuka.
3. Isi satu baris per varian: **Dev No** (wajib, tidak boleh dobel dalam satu trial), Dev name, Shade code,
   Shade name, Dosing range, MB LDR, TR No, **Hasil** (*OK* / *Not OK*), dan Catatan. Klik **Tambah varian**
   untuk menambah baris atau **Hapus** untuk membuangnya.
4. Klik **Simpan hasil**. Hasil bisa disimpan berkali-kali selama trial belum selesai.
5. Klik **Selesaikan trial**, isi catatan (opsional), lalu konfirmasi. Tombol ini baru aktif kalau ada minimal
   satu varian, setiap varian sudah punya Hasil, dan semua perubahan sudah disimpan. Nomor terima terbit,
   trial menjadi *Done*, permintaan pindah ke RESULT, dan pemilik permintaan mendapat notifikasi. Catatan yang
   Anda isi tampil di kartu trial sebagai *Catatan selesai trial*.

**Trial ulang:** kalau belum ada varian yang cocok, officer klik **Kirim ke lab** lagi dari status RESULT.
Trial baru dimulai dengan tabel varian kosong. Trial lama tetap tersimpan sebagai *Done*.

Dari varian **OK**, requester atau officer bisa langsung membuat SAMPLE (bagian 4d).

## 6. Pengiriman dan despatch

**Siapkan pengiriman** (officer):

- COLOR bisa dikirim setelah status RESULT. SAMPLE bisa dikirim setelah APPROVED.
- Di bagian **Pengiriman** pada halaman detail, klik **Siapkan pengiriman**, lalu isi:
  - **Penerima** otomatis diisi pemilik permintaan (marketing).
  - **Subject** (*Kirim Shade Card* / *Kirim Sample*, opsional) dan Catatan. Catatan tampil di bagian
    Pengiriman.
  - **Item dikirim**: untuk COLOR, varian OK dari trial terakhir. Untuk SAMPLE, item advice. Semua tercentang
    secara default, dan minimal satu harus dipilih.
- Klik **Buat pengiriman**. Permintaan pindah ke READY TO SEND. Untuk COLOR, nomor pengiriman terbit.
- Satu permintaan hanya punya satu pengiriman.

**Despatch** (role despatch atau officer):

1. Buka **TQM → Sample → Pengiriman**. Daftar menampilkan pengiriman *Siap kirim* (filter Status bisa diubah).
   Klik ikon **Despatch** di baris pengiriman, atau tombol **Despatch** di halaman permintaan.
2. Isi:
   - **Kurir** dan **Mata uang**, keduanya wajib. Mata uang default Rupiah.
   - **Berat kotor (kg)**, wajib dan lebih dari 0.
   - **Tarif per kg**, wajib dan boleh 0.
   - **Jumlah paket**, wajib dan minimal 1.
   - **Tanggal despatch**, wajib. Default hari ini.
   - **Dimensi**, opsional.
   - **Alamat kirim**: wajib untuk COLOR. Untuk SAMPLE, kalau dikosongkan sistem memakai *Ship address* dari
     advice.
3. Klik **Despatch**. Permintaan menjadi DESPATCHED dan pemilik permintaan mendapat notifikasi.

Setelah despatch, pengiriman **tidak bisa diubah**. Biaya kirim tidak dihitung sistem: tarif per kg hanya
dicatat.

## 7. Lampiran

Bagian **Lampiran** di halaman detail permintaan:

- Klik **Unggah** dan pilih file. File langsung terunggah, tanpa tombol simpan.
- Jenis file: gambar (JPEG, PNG, GIF, WebP) atau PDF, maksimal 10 MB per file.
- Kalau permintaan sudah punya varian lab, pilih dulu **Lampiran untuk**: *Request* (seluruh permintaan) atau
  varian tertentu (`<no trial> / <dev no>`).
- Ikon **Unduh** membuka file. Link unduhan berlaku 5 menit, jadi klik ulang kalau sudah kedaluwarsa.
- **Hapus** hanya bisa dilakukan oleh pengunggah atau officer.
- User MB tidak melihat dan tidak bisa mengunggah lampiran untuk varian dari trial supplier eksternal.
- Role despatch hanya bisa melihat lampiran.

## 8. Cetak dokumen

Setiap tombol cetak membuka tab baru. Klik **Cetak / Simpan PDF**, lalu pilih printer atau *Save as PDF*
dengan kertas A4.

| Tombol | Lokasi | Dokumen |
|---|---|---|
| **Cetak** | kepala halaman permintaan (setelah bernomor) | COLOR: *Sample Development Format*. SAMPLE: *Sample Advice* (item, properti teknis, total invoice) |
| **Cetak surat** | bagian Lab trial, per trial | *Surat Trial ke Supplier* |
| **Cetak label** | bagian Pengiriman | *Label Pengiriman* (customer, penerima, alamat, jumlah paket, berat) |

Tata letak masih bisa berubah setelah dibandingkan dengan cetakan Oracle lama oleh TQM.

## 9. Daftar dan detail permintaan

- **Filter**: pencarian (nomor, customer, produk), Type, Status, rentang tanggal dibuat. Kolom bisa diurutkan.
  Pencarian produk hanya mencari *Product* permintaan COLOR, belum nama produk di item SAMPLE. Untuk SAMPLE,
  cari dengan nomor `SMA-...` atau customer.
- **Halaman detail** menampilkan isi permintaan, tombol aksi yang boleh Anda jalankan, bagian Lab trial
  (COLOR), Pengiriman, Lampiran, dan panel **History**. History mencatat siapa melakukan aksi apa dan kapan,
  beserta catatan approve, alasan reject/cancel, atau nomor dokumen yang terbit (trial, terima, pengiriman,
  kurir). Catatan selesai trial dan catatan pengiriman tidak masuk History, tetapi tampil di bagian Lab trial
  dan Pengiriman.
- Kalau permintaan sudah diubah orang lain saat Anda menekan tombol (mis. sudah di-approve), aksi Anda
  ditolak dan halaman memuat ulang status terbaru. Periksa lagi sebelum mengulang.
- Saat Submit dan Duplicate, sistem memeriksa ulang data terhadap master yang berlaku. Kalau customer,
  lookup, atau mata uang yang dipakai sudah dinonaktifkan, perbaiki dulu draftnya.

## 10. Master data (admin)

Menu **TQM → Sample → Master**, empat tab:

| Tab | Isi | Catatan |
|---|---|---|
| **Lookup** | pilihan dropdown per kategori (sample form, polymer, luster, send reason, subject kirim, kurir, dst.) | kategori **CURRENCY** disinkron dari Oracle dan hanya bisa dibaca |
| **Base Color** | kode dan nama warna dasar | kode base color menjadi prefix kode color dan tidak bisa diubah. Base color nonaktif tidak bisa dipakai untuk color baru |
| **Color** | warna di bawah base color | kode color dibuat sistem: kode base + 3 digit urut |
| **Supplier** | MGT Masterbatch (internal) dan supplier eksternal | dipakai saat Kirim ke lab. Tanda *internal* menentukan apakah user MB boleh mengerjakan trial-nya |

Data tidak dihapus, melainkan **dinonaktifkan**. Data nonaktif tidak muncul sebagai pilihan baru, tapi
permintaan lama yang memakainya tetap tampil.

**Import Excel**: klik Import, unduh template, isi, lalu unggah. Pilih perlakuan untuk data duplikat:
*Skip* (abaikan), *Update* (timpa), atau *Error* (gagalkan). Import bersifat semua-atau-tidak-sama-sekali
per file: satu baris salah membatalkan seluruh file, dan daftar error per baris ditampilkan. Untuk Color,
jangan isi kode color karena dibuat sistem. **Export** mengunduh data sesuai filter yang aktif.

## Belum tersedia

Menyusul di fase berikutnya (PRD §4, §F5–F7):
- Feedback customer per item/varian, Redevelopment sebagai permintaan turunan, pengingat sampel tanpa feedback
- **Ajukan Costing** ke Cost Product Request dari feedback Approved
- Laporan pipeline, funnel, dan lead time
