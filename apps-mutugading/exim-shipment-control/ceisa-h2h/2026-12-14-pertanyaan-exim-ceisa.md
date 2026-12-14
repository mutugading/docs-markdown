**Perihal: Pertanyaan untuk rencana sinkron status PIB dari CEISA 4.0**

Halo tim Exim,

Kami sedang menyiapkan fitur agar status PIB (nomor & tanggal PIB, SPPB, jalur) bisa terisi otomatis dari CEISA di Import File, jadi tidak perlu diketik ulang atau dicek manual di portal CEISA. Sebelum mulai, kami perlu jawaban untuk beberapa hal berikut:

**1. Siapa yang mengajukan PIB?**
Apakah PIB diajukan memakai akun CEISA milik PT. Mutu Gading sendiri, atau memakai akun EMKL? Kalau berbeda-beda per EMKL atau per pelabuhan, mohon sebutkan EMKL mana saja.

**2. Bagaimana EMKL mengirim PIB ke CEISA?**
Apakah EMKL mengetik atau mengunggah PIB lewat portal CEISA, atau mengirimnya langsung dari sistem mereka (Host to Host / H2H)? Kalau belum tahu, mohon ditanyakan ke EMKL.
*Ini penting:* menurut dokumentasi resmi CEISA, status per nomor aju hanya bisa diambil untuk dokumen yang dikirim lewat H2H. Kalau EMKL memakai portal biasa, kemungkinan besar sistem kita tidak bisa membaca statusnya.

**3. Apakah kita sudah punya akun CEISA dan API key H2H?**
Untuk memakai API CEISA dibutuhkan dua hal:
- **Akun (username & password)** di Portal CEISA 4.0.
- **API key Host to Host**, didapat dengan mendaftar layanan H2H di Portal Pengguna Jasa. Persetujuannya dikirim lewat email.

Kalau perusahaan sudah punya akun Portal CEISA, akun itu bisa dipakai untuk **uji coba awal**. Yang masih perlu didaftarkan hanya API key H2H. Sebelum fitur dipakai sehari-hari, kami sarankan dibuat **akun khusus untuk sistem**, tidak memakai akun pribadi staf:
- Kalau staf mengganti password atau keluar dari perusahaan, sinkron otomatis langsung berhenti.
- Kalau CEISA hanya mengizinkan satu sesi per akun, sistem yang login berkala bisa membuat staf ter-logout dari portal (atau sebaliknya).
- Dengan akun sendiri, semua yang dilakukan sistem tercatat atas nama sistem, bukan atas nama staf.
- Akun sistem bisa diberi akses secukupnya saja, kalau portal mengizinkan pengaturan hak akses.

Mohon info juga: apakah akun Portal CEISA terikat ke satu orang (didaftarkan dengan NIK pribadi), atau bisa dibuat atas nama perusahaan?

Kalau belum ada, siapa yang bisa mengurus pendaftarannya? Kalau bisa, mohon daftarkan juga akun untuk server **development** (portal-dev.beacukai.go.id) agar kami bisa uji coba tanpa menyentuh data asli. Akun development terpisah dari akun production, jadi tetap perlu didaftarkan walaupun akun production sudah ada.
*Catatan:* username, password dan API key mohon jangan dikirim lewat chat atau email. Nanti kami atur cara serah terima yang aman.

**4. NITKU perusahaan**
Berapa NITKU PT. Mutu Gading (22 digit: NPWP 16 digit + kode cabang)? NITKU ini dipakai CEISA untuk mengenali perusahaan.

**5. Nomor aju lengkap (26 digit)**
Saat ini Import File hanya menyimpan 14 digit terakhir nomor aju. CEISA butuh nomor aju lengkap 26 digit (contoh: `04032001234520251204000398`).
- Apakah tim Exim bisa melihat nomor aju lengkap ini, misalnya dari EMKL atau dari portal CEISA?
- Apakah tim bersedia mengisinya di Import File setiap kali ada PIB baru?

**6. Satu contoh untuk uji coba**
Setelah akun dan API key ada, mohon berikan **satu nomor aju lengkap dari PIB nyata** yang diajukan EMKL. Kami akan mencoba membaca statusnya dari CEISA. Kalau berhasil, fitur bisa dilanjutkan. Kalau gagal, aksesnya perlu diatur dulu bersama EMKL.

**7. Dokumentasi PIA (opsional)**
Kalau akun CEISA sudah ada, mohon bantu buka panduan PIA di https://ceisa40.gitbook.io/pia-ceisa40/, terutama daftar **kode status dan kode respon**, lalu simpan atau ekspor untuk kami. Panduan ini hanya bisa dibuka setelah login.

Terima kasih 🙏
