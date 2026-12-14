KEMENTERIAN KEUANGAN DIREKTORAT JENDERAL
REPUBLIK INDONESIA BEA DAN CUKAI
API Collaboration
CEISA 4.0
NOVEMBER 2024
TRADE FACILITATOR INDUSTRIAL ASSISTANCE COMMUNITY PROTECTOR REVENUE COLLECTOR

Transformasi Sistem IT DJBC
Industry 3.0
| C1E990ISA 1499.50 |            | 1997     |     | 2003         | 2007        |           | 2013 |
| ----------------- | ---------- | -------- | --- | ------------ | ----------- | --------- | ---- |
| CFRS              | PIB DISKET | PIB EDII |     | PDE Tahap II | PORTAL INSW | C E I S A |      |
▪COBOL
▪Data Input diganti  ▪ Disket diganti EDI ▪Perubahan  ▪Integrasi dengan  ▪Centralized
▪Penerimaan Dok.
  modul importir +   ▪ Beberapa  proses bisnis 18 instansi ▪Integrated
| H/C |          | perubahan bisnis  |     |                |                  |                  |     |
| --- | -------- | ----------------- | --- | -------------- | ---------------- | ---------------- | --- |
|     |   disket |                   |     | ▪Rekonsiliasi  | ▪Otomasi proses  | ▪Inter-Connected |     |
▪Data Input di BC
|     |     | proses internal BC |     | pembayaran  | perijinan (Lartas) | ▪Automated |     |
| --- | --- | ------------------ | --- | ----------- | ------------------ | ---------- | --- |
▪Di 5 Kantor BC
dengan bank
(cid:0) National Forecast Strategy
|     |     |     | (cid:0) National Logistic Enabler |     | Industry  |     |     |
| --- | --- | --- | --------------------------------- | --- | --------- | --- | --- |
Smart Targeting System
|     | 2018 - 2024 |     | (cid:0) |     |     | 4.0 |     |
| --- | ----------- | --- | ------- | --- | --- | --- | --- |
(cid:0) Trade Balance Analysis
2

Arsitektur CEISA 4.0 CEISA 4.0 menyediakan infrastruktur digital untuk memfasilitasi
Dalam IT Blueprint 2018 perdagangan dan industri

Kanal Komunikasi Pengguna Jasa dengan CEISA 4.0
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Portal CEISA 4.0
❖ Portal digunakan untuk membuat dokumen
pabean pengganti Modul (PIB, PEB, TPB,
FTZ)
❖ Tracking status dan cetak respon secara
real-time
❖ Mengakses semua proses kepabeanan
dalam 1 sistem portal
❖ Akses menggunakan browser dan tidak
perlu menginstall aplikasi khusus di PC
atau Gadget
❖ Aplikasi akan memberikan alert yang
komunikatif pada saat pembuatan
dokumen
❖ Terintegrasi dengan sistem lainnya (kurs,
manifes, pajak dll)
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Host to Host vs Portal
Aspek Host to Host Portal
Kecepatan Lebih cepat karena data langsung Data perlu diketik ulang atau diupload
dikirim dari sistem internal perusahaan. melalui portal.
Fleksibilitas Perusahaan dapat melakukan Portal dibuat secara umum untuk seluruh
kustomisasi sesuai dengan kebutuhan pengguna jasa.
(ex. tampilan, manajemen user dan
role).
Integritas Data Lebih terjamin karena semaksimal Mungkin terjadi kesalahan input saat
mungkin tidak ada ketik ulang. proses ketik ulang atau upload data.
Nilai Tambah Memungkinkan integrasi dengan API Hanya dapat digunakan untuk mengirim
lain baik dari swasta maupun data dan menarik respon.
pemerintah.
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

CEISA 4.0 - Open API
Host to Host Open API
Membuka akses sistem Membuka akses beberapa
perusahaan ke sistem API untuk memudahkan
CEISA 4.0 melalui API pembuatan dokumen seperti:
Collaboration kepada - API Kurs
pengguna jasa kepabeanan - API Manifes
maupun platform. - API Pos Tarif
- API Status & Respon
Dokumentasi API
Kolaborasi
Menyediakan dokumentasi
Komunikasi data
untuk memudahkan
menggunakan API dan
perusahaan terhubung
Sistem CEISA bersifat pasif
dengan sistem CEISA
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Flow Host to Host
APIS-GW
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Entitas CEISA 4.0 API Collaboration
1. Pengguna API sekaligus yang merupakan Pengguna Jasa
2. Pengguna Jasa yang mengakses platform dari Pengguna API
3. Penyedia API yang merupakan pihak swasta dan K/L
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Cara terhubung dengan CEISA 4.0
1. Anda dapat melakukan pendaftaran di Portal CEISA 4.0
a. portal-dev.beacukai.go.id (Server Development untuk testing)
b. portal.beacukai.go.id (Server Production untuk data riil)
2. Lakukan autentikasi untuk mendapatkan token (dijelaskan pada slide berikut)
3. Integrasikan sistem perusahaan dengan API CEISA 4.0
4. Pedoman Integrasi Aplikasi (PIA) dapat dilihat pada API Collaboration
https://nlehub-portal.kemenkeu.go.id/#default/ceisa-introduction
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Langkah-langkah Host to Host CEISA40
1. Buat User Portal CEISA 40 melalui :
portal-dev.beacukai.go.id (Server Development untuk testing)
portal.beacukai.go.id (Server Production untuk data riil)
2. Cara Pendaftaran User dan Penggunaan Portal CEISA 4.0 dapat dilihat pada tautan berikut
https://www.youtube.com/watch?v=hCtapUS6HHY&t=8144s
3. Akses alamat Pedoman Integrasi Aplikasi pada
https://ceisa40.gitbook.io/pia-ceisa40/
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Langkah-langkah Host to Host CEISA40 (4)
Install API Tools (sebagai contoh disini menggunakan Postman https://www.postman.com/ )
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Langkah-langkah Host to Host CEISA40 (5)
Create Request baru dengan metode POST untuk mendapatkan token dengan mengakses
https://apisdev-gw.beacukai.go.id/nle-oauth/v1/user/login > (Server Development untuk testing)
https://apis-gw.beacukai.go.id/nle-oauth/v1/user/login (Server Production untuk data riil)
Perhatian :
● Pada tab Body, pilih format raw
dan type JSON
● Pastikan alamat service yang
diakses sesuai dengan user
password yang digunakan
(Server Dev dan Prod memiliki
manajemen user yang
berbeda)
● Isi pada tag access_token
merupakan bearer token yang
perlu dikirimkan bersama data
setiap kali melakukan akses
service
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Langkah-langkah Host to Host CEISA40 (6) Autentikasi
Create Request baru dengan metode POST untuk mengirimkan data dengan mengakses
https://apisdev-gw.beacukai.go.id/nle-oauth/v1/user/login > (Server Development untuk testing)
https://apis-gw.beacukai.go.id/nle-oauth/v1/user/login (Server Production untuk data riil)
Perhatian :
● Pada tab Authorization, pilih
Type Bearer Token
● Isikan bearer token yang
didapatkan dari slide
sebelumnya pada elemen
access_token
● Pastikan alamat service yang
diakses sesuai dengan user
password yang digunakan
(Server Dev dan Prod memiliki
manajemen user yang
berbeda)
● Jika sudah muncul response
pada bagian bawah maka
selamat, anda sudah berhasil
terhubung.
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Langkah-langkah Host to Host CEISA40 (6) Kirim Data
Create Request baru dengan metode POST untuk mengirimkan data dengan mengakses
https://apisdev-gw.beacukai.go.id/nle-oauth/v1/user/login > (Server Development untuk testing)
https://apis-gw.beacukai.go.id/nle-oauth/v1/user/login (Server Production untuk data riil)
Perhatian :
● Pada tab Body, pilih format raw
dan type JSON
● Isikan format JSON seperti
contoh yang ada pada
Pedoman Integrasi Aplikasi
● Pastikan alamat service yang
diakses sesuai dengan user
password yang digunakan
(Server Dev dan Prod memiliki
manajemen user yang
berbeda)
● Jika sudah muncul response
status 200 OK pada bagian
bawah maka selamat, anda
sudah berhasil mengirimkan
data.
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Langkah-langkah Host to Host CEISA40 (6) Validator
Create Request baru dengan metode POST untuk mengirimkan data dengan mengakses
https://apisdev-gw.beacukai.go.id/nle-oauth/v1/user/login > (Server Development untuk testing)
https://apis-gw.beacukai.go.id/nle-oauth/v1/user/login (Server Production untuk data riil)
Perhatian :
● Jika ada kesalahan pengisian
format maka server akan
memberikan respon failed
● Penjelasan detail dapat dilihat
pada kolom response di bawah
● nomorAju: type: string,
● nomor pengajuan dokumen
pabean 26 digit dengan format 4
digit kode kantor, 2 digit kode
dokumen pabean, 6 digit unik
perusahaan, 8 digit tanggal
pengajuan dengan format
YYYYMMDD, 6 digit
sequence/nomor urut pengajuan
dokumen pabean
●
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Pengguna Layanan API Host to Host
Jumlah Perusahaan yang telah 612
Implementasi API Host to Host
2.063.379
Jumlah Dokumen yang berhasil
terkirim melalui API Host to Host
( 41.12 %)
Data 1 Jan - 11 Nov 2024 (DIKC)
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA

Thanks!
Any questions?
www.linkedin.com/in/tagara
KEMENTERIAN KEUANGAN REPUBLIK INDONESIA
