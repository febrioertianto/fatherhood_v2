# BUSINESS REQUIREMENTS DOCUMENT (BRD)
## FATHERHOOD (FH) - MOBILE DEVICE MANAGEMENT & EDUCATIONAL QUIZ INTERCEPTOR
**Versi Dokumen:** 1.0.12  
**Tanggal Rilis:** 16 November 2026  
**Penulis / Product Owner:** F_E_W (Febrio Ertianto)  
**Production:** F_E_W Production  
**Slogan:** *"Quiz First, Play More"*  
**Platform Target:** Android (Flutter 3.13.6, Dart 3.1.3, Kotlin Native MDM, Android SDK 34) & Web  
**Status:** Production Ready (v1.0.12)  

---

## 1. PENDAHULUAN & LATAR BELAKANG

### 1.1 Latar Belakang
Sebagai seorang ayah dari anak pertama berusia 6 tahun (kelas 1 SD) dan anak kedua berusia 8 tahun (kelas 2-3 SD), terdapat keresahan mendalam mengenai pemanfaatan waktu layar (*screen time*) pada penggunaan gadget sehari-hari. Gadget berupa HP dan tablet yang semestinya menjadi sarana belajar dan bermain digital, pada praktiknya kerap digunakan melebihi batas waktu wajar, dengan kecenderungan dominan hanya untuk bermain game (seperti Roblox, game aksi) dan menonton YouTube tanpa henti, sehingga anak sulit diajak dan lupa untuk belajar.

Upaya konvensional seperti mematikan gadget secara paksa seringkali memicu konflik emosional antara orang tua dan anak. Menghadapi era digital, pendekatan edukasi anak perlu disesuaikan dengan mengadopsi platform digital itu sendiri: menghadirkan metode belajar yang menyatu secara alami di sela-sela aktivitas bermain (*gamified & interspersed learning*).

Atas dasar kebutuhan nyata tersebut, diinisiasi pembuatan aplikasi mobile berbasis konsep **MDM (Mobile Device Management)** bernama **"Fatherhood" (FH)**. Konsep utamanya adalah menghadirkan sistem penjaga layar cerdas yang secara adil memberikan waktu bermain, namun ketika waktu bermain habis, aplikasi akan menginterupsi layar secara otomatis layaknya iklan game edukatif (*interstitial quiz interceptor*), mewajibkan anak menjawab 5 hingga 20 pertanyaan mata pelajaran sekolah dasar hingga mencapai nilai kelulusan tertentu sebelum diperbolehkan melanjutkan aktivitas gadget.

### 1.2 Masalah yang Dihadapi (Problem Statement)
1. **Ketimpangan Porsi Belajar vs Bermain:** Anak menghabiskan sebagian besar waktu gadget untuk hiburan non-edukatif (game dan YouTube).
2. **Ketiadaan Pembatasan Bersyarat Edukasi:** Fitur parental control bawaan sistem operasi umumnya hanya bersifat memblokir total akses (*screen curfew*) atau membatasi durasi tanpa memberikan alternatif jalan keluar yang mendidik (*semi-batasan akses* berbasis tantangan kuis).
3. **Celah Keamanan dan Bypass Anak:** Anak-anak modern sangat cerdas mencari celah untuk keluar dari aplikasi pembatas, seperti menekan tombol Home, berpindah aplikasi (*App Switcher*), meminimalkan video ke mode Picture-in-Picture (PiP), merestart perangkat (*reboot*), atau melakukan logout akun.
4. **Kebutuhan Pengawasan Fleksibel Lintas Perangkat:** Orang tua membutuhkan kendali instan dari jarak jauh (*remote lock & time adjust*) tanpa perlu mengonfigurasi server rumit, serta opsi dispensasi darurat (*Free Space*) yang tetap dalam koridor pengawasan ketat.

### 1.3 Tujuan (Objectives)
1. **Memfasilitasi Pembelajaran Terintegrasi:** Menyelipkan kuis mata pelajaran SD yang adaptif sesuai umur dan tingkat kelas anak (Usia 6 tahun / Kelas 1 SD dan Usia 8 tahun / Kelas 2-3 SD) di tengah penggunaan gadget.
2. **Penegakan Kuis Interupsi Otomatis (MDM Interceptor):** Mengunci antarmuka perangkat secara otomatis saat waktu bermain habis, memaksa anak menyelesaikan kuis kelulusan di atas aplikasi apapun yang sedang berjalan (termasuk YouTube layar penuh maupun PiP).
3. **Manajemen Soal & Pembelajaran bagi Orang Tua:** Menyediakan fasilitas bagi orang tua untuk mengelola bank soal kustom, memilih mata pelajaran aktif, serta menentukan standar batas nilai kelulusan.
4. **Manajemen Screen Time Berkeadilan (*Fairplay Session*):** Menghitung waktu bermain secara adil hanya saat layar menyala dan digunakan aktif, bukan saat layar padam di saku.
5. **Akses Darurat Terverifikasi (*Free Space Bypass*):** Menyediakan mekanisme pembukaan akses darurat dengan persetujuan orang tua melalui OTP 4 digit real-time, email, jadwal sekolah, maupun PIN deterministik offline.

### 1.4 Manfaat (Benefits)
* **Bagi Anak:** Membangun kebiasaan (*habit*) belajar berkala secara menyenangkan, melatih daya ingat pelajaran sekolah melalui format kuis ceria penuh warna, serta menumbuhkan kesadaran bahwa waktu bermain diperoleh setelah kewajiban belajar ditunaikan (*"Quiz First, Play More"*).
* **Bagi Orang Tua:** Memberikan ketenangan pikiran (*peace of mind*) karena aktivitas gadget anak termonitor dan terbatasi secara sehat, dapat mengunci atau menambah waktu bermain anak dari jarak jauh secara real-time, serta mendapatkan rekap nilai hasil kuis anak secara transparan.

---

## 2. RUANG LINGKUP & FITUR APLIKASI (SPESIFIKASI v1.0.12)

Pengembangan aplikasi Fatherhood (FH) hingga versi 1.0.12 mencakup seluruh arsitektur antarmuka, native kiosk enforcer Android, sinkronisasi cloud real-time, dan tata kelola kuis edukatif sebagai berikut:

### 2.1 Autentikasi, Login, & Proteksi Akun
* **Tampilan Ceria & Full Color:** Antarmuka login dirancang menarik dan ramah anak dengan highlight identitas aplikasi:
  * Nama Aplikasi: **Fatherhood**
  * Slogan: *"Quiz First, Play More"*
  * Production: **F_E_W Production**
* **Quick Profile Switcher:** Tersedia *profile chip* instan di halaman login untuk beralih antar akun (Anak: Dhirash/Dhevranzo, Orang Tua: Ayah F_E_W/Buna Bela) guna memudahkan pengujian demo dan operasional keluarga.
* **Role-Based Access Control (RBAC):** Sistem membedakan secara tegas antarmuka dan hak akses antara peran **Anak** dan peran **Orang Tua**.
* **Proteksi Logout Berizin Sandi Orang Tua (Anti-Logout Bypass):**
  * Untuk mencegah anak membobol pengawasan dengan cara logout dari aplikasinya, proses logout di role Anak diwajibkan memasukkan kata sandi akun Orang Tua yang terhubung.
  * **Anti-Bruteforce Lockout:** Jika kata sandi salah dimasukkan sebanyak 3 kali berturut-turut, fitur logout otomatis dikunci (*lockout*) selama **5 menit**.

---

### 2.2 Master User (Manajemen Pengguna)
Manajemen pengguna mengelola profil orang tua dan anak dalam satu ekosistem keluarga:
* **Struktur Atribut Pengguna:**  
  `ID`, `NAMA`, `USERNAME`, `ID_ORTU1`, `ID_ORTU2`, `EMAIL`, `ROLE` (*Anak* / *Orang Tua*), `PASSWORD`, `USIA` (*khusus role Anak*).
* **Data Pengguna Bawaan (Pre-seeded Users):**
  | No | ID | Nama Lengkap | Username | ID Ortu 1 | ID Ortu 2 | Email | Role | Password Default | Usia |
  |:---:|:---:|:---|:---|:---:|:---:|:---|:---:|:---|:---:|
  | 1 | `F0001` | Dhirash Raiseiya S | `dhirash.sanofela` | `F0003` | `F0004` | `raiseiyasanofela17@gmail.com` | Anak | `Dhirash123@` | 6 |
  | 2 | `F0002` | Dhevranzo Rafazya S | `dhevranzo.sanofela` | `F0003` | `F0004` | `dhevranzo.sanofela24@gmail.com` | Anak | `Ndhev123@` | 8 |
  | 3 | `F0003` | F_E_W | `febrioertianto` | - | - | `febrioertianto@gmail.com` | Orang Tua | `Ayah123@` | - |
  | 4 | `F0004` | Buna Bela | `begabriella` | - | - | `begabriella@gmail.com` | Orang Tua | `Bunda123@` | - |

---

### 2.3 Master Question (Bank Soal 6 Mata Pelajaran & Kurikulum Adaptif)
* **Klasifikasi Umur Adaptif:** Bank soal otomatis disajikan sesuai usia anak yang terdaftar pada menu Master User:
  * **Usia 6 Tahun (Kelas 1 SD):** Materi pengenalan dasar berhitung, membaca kosakata sederhana, aturan sopan santun dan Pancasila, kosakata dasar Bahasa Arab (keluarga, warna, anggota tubuh), serta pengamatan alam sekitar.
  * **Usia 8 Tahun (Kelas 2–3 SD):** Materi logika perkalian/pembagian dasar, tata bahasa Inggris, nilai kebangsaan, serta sains fenomena alam.
* **Cakupan 6 Mata Pelajaran Lengkap:**
  1. **Matematika (Math)** 📐
  2. **Bahasa Inggris (English)** 🔤
  3. **Pendidikan Kewarganegaraan (PKN)** 🇮🇩
  4. **Bahasa Arab** 🕌
  5. **Science** 🔬
  6. **Ilmu Pengetahuan Alam (IPA)** 🌿
* **Randomisasi Soal & Opsi Jawaban:** Setiap sesi kuis menampilkan soal acak dengan urutan opsi pilihan ganda (A, B, C, D) yang selalu diacak (*shuffled*) agar anak tidak menghafal posisi huruf.
* **Anti-Cheat Visual Parity Sanitizer (Perbaikan Celah Emotikon):**
  * Seluruh bank soal (126+ pertanyaan) menerapkan aturan paritas visual yang ketat: jika sebuah pertanyaan menggunakan emotikon/ikon penunjang pada opsi jawaban, maka **keempat pilihan jawaban (A, B, C, D) wajib memiliki emotikon serupa**. Sebaliknya, jika berupa teks polos, maka seluruh opsi polos tanpa emotikon.
  * Meniadakan pola tebakan anak di mana jawaban benar sebelumnya mudah ditebak karena menjadi satu-satunya opsi yang memiliki emotikon/gambar.
* **Fitur Edukasi "Tahukah Kamu?":** Setelah anak menjawab, sistem menyajikan ulasan konsep berupa fakta sains dan pengetahuan umum yang interaktif dan ramah anak.
* **Manajemen Soal Kustom Orang Tua (CRUD Question):**
  * Orang tua dapat menambah (*create*), melihat (*read*), mengubah (*update*), dan menghapus (*delete*) soal kustom khusus untuk anaknya kapan saja tanpa batasan kuota entry.

---

### 2.4 Set Up Question & Pengaturan Screen Time
* **Jumlah Pertanyaan per Sesi:** Dapat diatur menggunakan slider mulai dari minimal **5** hingga maksimal **20 pertanyaan**.
* **Filter Mata Pelajaran Aktif:** Komponen *Checkbox Multi-Select* memungkinkan orang tua memilih kombinasi mata pelajaran apa saja yang diujikan pada sesi kuis.
* **Interval Screen Time Bermain:**
  * Pilihan interval waktu jeda bermain: **15, 30, 45, 60, dan 90 menit**.
  * **Nilai Default Standar:** **60 Menit** (disesuaikan pada v1.0.5 dari sebelumnya 30 menit).
* **Standar Evaluasi Kelulusan Kuis (Skala 10 – 100):**
  * `10 – 60`: *"Kamu Perlu Belajar Lebih Giat"* (Gagal / Tidak Lulus, wajib mengulang sesi kuis baru dengan soal berbeda, perangkat tetap terkunci).
  * `61 – 79`: *"Sedikit lagi kamu berhasil"* (Gagal / Tidak Lulus, wajib mengulang sesi kuis baru, perangkat tetap terkunci).
  * `80 – 100`: *"Yeaayy Kamu Cerdas"* (Lulus, layar terbuka secara otomatis, anak diperbolehkan melanjutkan bermain gadget selama durasi interval yang ditentukan).
* **Manajemen Sisa Waktu Jarak Jauh (*Remote Playtime Adjustment*):**
  * Orang tua dapat memantau sisa waktu bermain anak secara real-time dari HP Orang Tua.
  * Orang tua dapat menambah (+15 mnt), menyetel sisa waktu anak secara fleksibel, atau langsung menekan tombol **"Kunci Kuis Sekarang 🔒"** untuk seketika mengakhiri waktu bermain dan mempush kuis ke HP anak.
* **Jadwal Free Space Sekolah (FS1 - Scheduled School Days):**
  * Pengaturan hari bebas kuis (misal: Senin sampai Jumat) untuk menghormati jam sekolah anak, di mana kuis tidak akan menginterupsi aktivitas gadget anak sepanjang hari sekolah yang dipilih (00:00 - 23:59).

---

### 2.5 Manage Device & MDM Kiosk Enforcer (Arsitektur Penguncian Android)
Merupakan pilar inti keamanan Fatherhood yang memastikan kuis benar-benar dikerjakan tanpa dapat di-bypass oleh anak:
* **Background Foreground Service 24/7 ([MdmForegroundService.kt](file:///d:/Data%20Pribadi/PROJECT%20APP/Fatherhood/Project%20Fatherhood/android/app/src/main/kotlin/com/fewproduction/fatherhood/MdmForegroundService.kt)):**
  * Service sistem Android yang berjalan terus-menerus dengan ongoing notification berprioritas tinggi, kebal dari pembunuhan proses (*low memory killer*) oleh OS Android.
* **Fairplay Active Screen Session:**
  * Perhitungan hitungan mundur waktu bermain hanya berjalan saat layar HP anak **aktif dan menyala** (`ACTION_SCREEN_ON`, `isInteractive`).
  * Saat layar HP mati atau anak meletakkan HP di saku, hitungan mundur otomatis dijeda (*paused*). Waktu bermain anak tidak akan berkurang sia-sia saat layar mati.
* **Zero-Delay Instant Lock & Push (v1.0.12):**
  * Meniadakan jeda 3 detik (*grace period*). Begitu waktu habis atau tombol "Kunci Kuis Sekarang" ditekan oleh orang tua, sistem langsung mengunci seketika dalam hitungan milidetik.
* **Full Screen Intent Notification (Menembus Batasan Background Android 10–14):**
  * Menggunakan API Android resmi `.setFullScreenIntent(pendingIntent, true)` dengan prioritas `PRIORITY_MAX` dan kategori `CATEGORY_ALARM`.
  * Memungkinkan service Fatherhood mengangkat layar kuis secara paksa ke latar depan melompati aplikasi YouTube atau game tanpa terblokir oleh kebijakan *Background Activity Start Restrictions* Android OS.
* **Impenetrable Overlay Kiosk Window:**
  * Menampilkan overlay sistem `TYPE_APPLICATION_OVERLAY` berwarna gelap solid yang menutupi 100% layar fisik dari ujung ke ujung.
  * **Sentuhan Anti-Tembus:** Menghapus flag `FLAG_NOT_TOUCH_MODAL` sehingga seluruh sentuhan layar diserap penuh oleh Fatherhood; anak **tidak dapat menyentuh aplikasi lain atau YouTube di baliknya**.
  * Menyajikan dua opsi tombol aksi terisolasi: **[Mengerjakan Soal ✏️]** dan **[Free Space 🔑]**.
* **Penanganan Tuntas YouTube PiP & Background Media (v1.0.12):**
  * **Hardware Stream Mute:** Saat kuis aktif, sistem langsung membisukan stream audio: `audioManager.adjustStreamVolume(STREAM_MUSIC, ADJUST_MUTE, 0)`.
  * **Media Pause Event:** Mengirimkan global keyevent `KeyEvent.KEYCODE_MEDIA_PAUSE`.
  * **Exclusive Audio Focus Stealing:** Mengambil fokus audio eksklusif (`AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE` dengan atribut `USAGE_ALARM`). Berdasarkan spesifikasi OS Android, pemutar video YouTube dan browser wajib menjeda (*pause*) video seketika. Di layar PiP, video YouTube otomatis berhenti dan menampilkan layar hitam jeda.
  * **Restorasi Otomatis:** Begitu kuis lulus atau Free Space dibuka, audio di-*unmute* kembali (`ADJUST_UNMUTE`).
* **Penutupan Seluruh Celah Bypass (Anti-Circumvention):**
  * **Celah Tombol Home & App Switcher:** Ditutup melalui penanganan event lifecycle `onUserLeaveHint` di [MainActivity.kt](file:///d:/Data%20Pribadi/PROJECT%20APP/Fatherhood/Project%20Fatherhood/android/app/src/main/kotlin/com/fewproduction/fatherhood/MainActivity.kt) yang langsung menarik kembali kuis ke layar terdepan (`FLAG_ACTIVITY_REORDER_TO_FRONT`).
  * **Celah Restart / Reboot Device:** Dilengkapi receiver native `BootReceiver.kt` (`ACTION_BOOT_COMPLETED`) yang langsung mendeteksi status penguncian terakhir dari storage saat HP baru menyala dan langsung mengunci layar jika waktu bermain masih 0.
  * **Pemberantasan Loop Kuis (*Anti Re-Lock Guard*):** Mekanisme filter presisi berbasis `lastUnlockTimestamp` pada background poller dan dashboard Flutter untuk mencegah pesan remote lock lama mengunci ulang anak setelah kuis berhasil diselesaikan.

---

### 2.6 Free Space Akses (Dual-Mode Bypass Berizin Orang Tua)
Fitur dispensasi darurat untuk membuka akses gadget tanpa mengerjakan kuis:
* **Mode 1: Jadwal Sekolah (FS1 - Scheduled Free Space):**
  * Otomatis aktif sepanjang hari yang telah ditentukan oleh orang tua (bebas kuis selama jam sekolah).
* **Mode 2: Permintaan Kode OTP On-Demand (FS2):**
  1. **Pengajuan oleh Anak:** Anak menekan tombol "Free Space" pada dialog atau layar kuis, memilih akun orang tua, dan menekan "Minta Kode Sandi (4 Digit)".
  2. **Proteksi Anti-Bruteforce Rate Limiting:** Maksimal 3 kali pengajuan per 15 menit. Jika melampaui, sistem menerapkan pendinginan (*cooldown*) selama 15 menit.
  3. **Generasi & Pengiriman OTP 4 Digit:**
     * Sistem men-generate 4 digit angka unik acak dengan masa berlaku ketat **2 menit**.
     * Dikirimkan secara ganda: melalui email orang tua via SMTP Gmail (`fatherhoodofficial24@gmail.com`) dan melalui cloud channel sync real-time.
  4. **Pengesahan Orang Tua di Aplikasi HP Orang Tua:**
     * Orang tua melihat daftar permintaan yang masuk secara real-time, memilih durasi bypass (**15, 30, 45, atau 60 menit**), dan menekan tombol *"Sah-kan"*.
  5. **Instant Visual Feedback & Auto-Unlock di HP Anak:**
     * Begitu orang tua mengesahkan di HP-nya, HP anak seketika mendeteksi persetujuan tersebut, menampilkan kartu animasi perayaan hijau:  
       **`🎉 PENGESAHAN DITERIMA! Orang Tua telah mengesahkan Free Space (X Menit). Membuka akses...`**
     * **Sistem langsung membuka kunci perangkat dan menghitung mundur waktu bermain secara otomatis tanpa mewajibkan anak menekan tombol "Buka Akses" lagi**.
* **Fitur Cadangan: PIN Darurat Offline 6 Digit:**
  * Jika kedua HP tidak memiliki koneksi internet/Wi-Fi sama sekali, sistem menyediakan algoritma deterministik offline berbasis benih OTP 4 digit. Orang tua dapat memberikan 6 digit PIN darurat offline yang diakui langsung oleh aplikasi HP anak secara lokal.

---

### 2.7 Monitoring Nilai & Notifikasi Kelulusan
* **Riwayat Nilai Kuis (History 10 Row):**
  * Tersedia dialog riwayat nilai kuis yang dapat diakses dengan mengetuk kartu *"Nilai Terakhir"* pada dashboard anak maupun dashboard orang tua.
  * Menampilkan 10 riwayat pengerjaan sesi kuis terakhir yang tersimpan rapi dengan rincian:
    * Timestamp pengerjaan berformat: `[dd:mm:yyyy hh:mm:ss]`
    * Skor Nilai (0 – 100) dan Status Kelulusan (Lulus 🎉 / Belum Lulus 📚)
    * Mata Pelajaran & Jumlah Jawaban Benar dari Total Soal
* **Notifikasi Kelulusan Real-Time ke HP Orang Tua:**
  * Setiap kali anak berhasil menyelesaikan dan meluluskan sesi kuis, sistem menyiarkan event `QUIZ_COMPLETED` ke cloud channel, memberikan ketenangan bagi orang tua bahwa anak telah belajar dengan baik.

---

## 3. ARSITEKTUR TEKNIS & INTEGRASI SISTEM

### 3.1 Diagram Alur Kerja Sistem (System Workflow)

```mermaid
flowchart TD
    A["Anak Bermain Gadget (YouTube / Game)"] --> B{"Layar Aktif & Menyala?"}
    B -- "Tidak (Layar Mati/Saku)" --> C["Timer Dijeda (Fairplay Session)"]
    B -- "Ya" --> D["Hitungan Mundur Timer Berjalan"]
    D --> E{"Waktu Habis (00:00) ATAU Remote Lock Ortu?"}
    E -- "Belum" --> B
    E -- "Ya" --> F["Instant Lock & Hardware Audio Mute"]
    F --> G["FullScreenIntent Notification + WindowManager Overlay"]
    G --> H["Layar YouTube / Game Terblokir Total"]
    H --> I{"Pilihan Anak"}
    I -- "Mengerjakan Soal" --> J["Sesi Kuis 6 Mapel Tampil"]
    I -- "Free Space (FS2)" --> K["Request OTP 4 Digit ke Ortu"]
    K --> L["Ortu Sah-kan Durasi di HP Ortu"]
    L --> M["Auto-Unlock Real-Time di HP Anak"]
    M --> A
    J --> N{"Nilai Kuis >= 80?"}
    N -- "Tidak (Nilai < 80)" --> O["Kuis Ulang Baru / Opsi Free Space"]
    O --> J
    N -- "Ya (Lulus!)" --> P["Perayaan Konfeti & Catat History 10 Row"]
    P --> Q["Broadcast Notifikasi Lulus ke HP Ortu"]
    Q --> R["Unlock Device & Reset Timer (Default 60 Mnt)"]
    R --> S["Anti Re-Lock Guard Aktif (Abaikan Lock Lama)"]
    S --> A
```

### 3.2 Komponen Teknologi (Tech Stack)
* **Mobile Framework:** Flutter 3.13.6 (Channel stable, Dart SDK 3.1.3).
* **Native Android Core:** Kotlin dengan Android Target SDK 34 (Android 14) dan Min SDK 21 (Lollipop).
* **Native MDM Enforcer:** [MdmForegroundService.kt](file:///d:/Data%20Pribadi/PROJECT%20APP/Fatherhood/Project%20Fatherhood/android/app/src/main/kotlin/com/fewproduction/fatherhood/MdmForegroundService.kt) (Foreground Service, WindowManager System Alert Window, AudioFocusManager, FullScreenIntent Notification).
* **Penyimpanan Data Lokal:** `SharedPreferences` dengan serialisasi JSON terstruktur, transaksional, dan auto-healing.
* **Real-Time Cross-Device Sync:** Cloud sync instan tanpa setup database server pihak ketiga menggunakan topic ntfy.sh (`fatherhood_fs_production_few24`) dengan polling berkala 2 detik pada thread background native.
* **Layanan Pengiriman Email:** Package `mailer` terintegrasi dengan Google SMTP TLS/SSL via `fatherhoodofficial24@gmail.com`.
* **Desain UI/UX:** Material 3, Google Fonts (Poppins), Custom Particle Celebration Engine (Konfeti).
* **Repository Source Code:** GitHub (`https://github.com/febrioertianto/fatherhood`).

---

## 4. NOMOR VERSION & CHANGE LOG (TABEL RIWAYAT PERUBAHAN)

Sub-bab ini merangkum kronologi lengkap perjalanan pembaruan aplikasi Fatherhood dari rilis inisial (v1.0.0) hingga versi produksi terkini (v1.0.12):

| Nomor Version | Tanggal Rilis | Ringkasan Perubahan (*Change Log*) | Catatan QA Terkait |
|:---:|:---:|:---|:---:|
| **v1.0.0** | 31 Okt 2026 | **Initial Production Release:**<br>• Implementasi fondasi aplikasi Fatherhood berbasis Flutter.<br>• Fitur Login ceria multi-role (*Quiz First, Play More*).<br>• Manajemen Master User (Akun anak Dhirash & Dhevranzo; Ortu F_E_W & Buna Bela).<br>• Bank Soal 6 Mata Pelajaran (Matematika, Bhs Inggris, PKN, Bhs Arab, Science, IPA).<br>• Pengaturan Setup Kuis (slider 5–20 soal, interval screen time 15–90 menit default 30 menit).<br>• Standar penilaian kelulusan skala 10–100 (ambang batas >= 80).<br>• Layar intervensi kuis dan bypass Free Space via OTP 4 digit & email SMTP Gmail. | Base BRD Baseline |
| **v1.0.1** | 01 Nov 2026 | **UI Refinement & Navigasi:**<br>• Perapian styling antarmuka dashboard orang tua dan anak.<br>• Validasi form login dan penanganan navigasi role yang lebih stabil.<br>• Perbaikan seeding master user di penyimpanan lokal SharedPreferences. | QA #1 |
| **v1.0.2** | 02 Nov 2026 | **Stabilitas Timer & Flow OTP:**<br>• Peningkatan kestabilan countdown timer lokal perangkat anak.<br>• Perbaikan validasi kadaluarsa kode OTP Free Space tepat 2 menit.<br>• Optimalisasi koneksi SSL/TLS pada pengiriman email SMTP Gmail. | QA #2 |
| **v1.0.3** | 03 Nov 2026 | **Fix Push Foreground & Free Space Dual-Mode:**<br>• Memperbaiki popup *"Waktu bermain habis"* yang sebelumnya berkedip/hilang seketika.<br>• Menambahkan tombol *"Free Space (FS2)"* langsung di sebelah tombol *"Mengerjakan Soal"* pada dialog waktu habis.<br>• Memperkenalkan fitur **Jadwal Free Space Sekolah (FS1)** untuk hari belajar sekolah (Senin–Jumat bebas kuis). | QA #3 |
| **v1.0.4** | 05 Nov 2026 | **Fairplay Screen Timer & Penutupan Celah Bypass:**<br>• **Fairplay Active Screen Session:** Perhitungan timer hanya berkurang saat layar HP anak menyala dan interaktif (`ACTION_SCREEN_ON`).<br>• Perbaikan bug layout *"high overflowed by 21 pixel"* pada layar beresolusi kecil.<br>• Perbaikan bug countdown sesi kuis berulang yang macet di 00:00.<br>• **Penutupan Celah Home & App Switcher:** Mengunci tombol navigasi Home/Recent agar anak tidak bisa kabur ke YouTube/game saat kuis.<br>• **Proteksi Logout:** Wajib memasukkan kata sandi Orang Tua dengan lockout 5 menit jika salah 3 kali.<br>• **Anti-Bypass Reboot:** Memasang `BootReceiver` agar device tetap terkunci jika anak mencoba mematikan dan menyalakan ulang HP. | QA #4 |
| **v1.0.5** | 07 Nov 2026 | **Anti-Kedipan Layar, Default 60 Mnt, & Remote Playtime:**<br>• Menghilangkan bug layar berkedip (*screen blinking/thrashing*) saat transisi simulasi dan waktu habis.<br>• Memperkaya bank soal tematik SD kelas 1.<br>• **Mengubah default waktu bermain menjadi 60 menit** (sebelumnya 30 menit).<br>• **Remote Time Management:** Fitur bagi orang tua untuk menambah (+15 mnt), memotong, atau mengunci waktu bermain anak dari HP Orang Tua secara real-time.<br>• Memperbaiki sinkronisasi durasi Free Space agar waktu bertambah sesuai tombol yang disahkan orang tua. | QA #5 |
| **v1.0.6** | 08 Nov 2026 | **Pembersihan Notifikasi & Verifikasi Default:**<br>• Menghilangkan notifikasi berlebih pada mode "Simulasi Waktu Habis" agar tidak mengganggu antarmuka.<br>• Memastikan inisialisasi default 60 menit konsisten di seluruh lapisan state. | QA #6 |
| **v1.0.7** | 09 Nov 2026 | **Perbaikan Presisi Layar On/Off:**<br>• Memperbaiki bug di mana menyalakan layar (*screen on*) langsung memicu kuis padahal sisa waktu bermain masih panjang.<br>• Menggunakan `SystemClock.elapsedRealtime()` pada native Android untuk pelacakan delta waktu yang presisi dan kebal manipulasi jam HP. | QA #7 |
| **v1.0.8** | 11 Nov 2026 | **Foreground Service 24/7, History 10 Row, & Multi-Entry Soal:**<br>• Menghadirkan Android Foreground Service [MdmForegroundService.kt](file:///d:/Data%20Pribadi/PROJECT%20APP/Fatherhood/Project%20Fatherhood/android/app/src/main/kotlin/com/fewproduction/fatherhood/MdmForegroundService.kt) dengan ongoing notification agar timer tidak terhenti saat anak asyik bermain game berat.<br>• Memperbaiki bug penambahan custom soal orang tua agar dapat menambah soal ke-2, ke-3, dst tanpa tertimpa.<br>• **Notifikasi Kelulusan Kuis:** Broadcast real-time ke HP orang tua saat anak menyelesaikan kuis.<br>• **History Nilai Kuis (10 Row):** Menampilkan riwayat 10 sesi terakhir dengan format presisi `[dd:mm:yyyy hh:mm:ss]` dan skor nilai saat mengetuk kartu *"Nilai Terakhir"*. | QA #8 |
| **v1.0.9** | 13 Nov 2026 | **Anti-Cheat Visual Parity Sanitizer:**<br>• Mengatasi celah pola tebakan kuis di mana anak hanya memilih opsi yang memiliki emotikon/gambar.<br>• Standardisasi 126 bank soal: seluruh opsi A, B, C, D wajib seragam (semua beremotikon atau semua teks polos).<br>• Auto-migration engine `has_migrated_anticheat_v109_clean_bank` untuk pembaruan instan pada storage lokal. | QA #9 |
| **v1.0.10** | 14 Nov 2026 | **Investigasi Kunci Kuis Sekarang & YouTube PiP:**<br>• Penelusuran penyebab kegagalan remote lock saat Flutter berada di background.<br>• Pemetaan alur Picture-in-Picture (PiP) YouTube pada layer sistem `WINDOWING_MODE_PINNED`. | QA #10 (Part 1) |
| **v1.0.11** | 14 Nov 2026 | **Native Background Cloud Poller & Auto-Unlock Free Space:**<br>• Menambahkan thread HTTP poller mandiri pada native service Android agar perintah *"Kunci Kuis Sekarang"* langsung dieksekusi meski Flutter sedang *sleep* di background.<br>• **Feedback & Auto-Unlock Free Space:** Dialog HP anak menampilkan kartu konfirmasi visual hijau dan langsung membuka akses tanpa perlu anak menekan tombol submit lagi.<br>• **Audio Focus Stealing & Media Pause:** Mengirimkan `KEYCODE_MEDIA_PAUSE` dan merequest exclusive transient audio focus saat kuis aktif untuk menghentikan pemutaran audio/video YouTube. | QA #10 (Part 2) |
| **v1.0.12** | 16 Nov 2026 | **Zero-Delay Instant Lock, FullScreenIntent, Impenetrable Overlay, & Anti Re-Lock:**<br>• **Zero-Delay Instant Lock:** Menghilangkan jeda 3 detik (*grace period*); penguncian dan push kuis langsung dieksekusi seketika saat waktu habis atau remote lock ditekan.<br>• **Full Screen Intent Notification:** Menggunakan `.setFullScreenIntent(pendingIntent, true)` dengan `CATEGORY_ALARM` dan `PRIORITY_MAX` untuk menembus proteksi background Android 10–14 dan mengangkat kuis langsung di depan YouTube.<br>• **Impenetrable Overlay Kiosk Window:** Menghapus flag `FLAG_NOT_TOUCH_MODAL` pada WindowManager overlay sehingga 100% sentuhan diserap dan tidak tembus ke pemutar YouTube di baliknya.<br>• **Hardware Stream Mute:** Mute audio seketika menggunakan `audioManager.adjustStreamVolume(STREAM_MUSIC, ADJUST_MUTE, 0)` saat terkunci, dan *unmute* saat lulus kuis.<br>• **Pemberantasan Loop Kuis (*Anti Re-Lock Guard*):** Mekanisme filter presisi berbasis `lastUnlockTimestamp` pada Kotlin Service dan Flutter Dashboard untuk memastikan pesan remote lock lama tidak mengunci ulang anak setelah kuis berhasil diselesaikan.<br>• **Single Execution Navigation Guard:** Menambahkan guard `_hasTriggeredPassNavigation` pada [quiz_interceptor_screen.dart](file:///d:/Data%20Pribadi/PROJECT%20APP/Fatherhood/Project%20Fatherhood/lib/screens/child/quiz_interceptor_screen.dart) untuk mencegah pemanggilan ganda navigasi setelah kuis lulus.<br>• **Interval Polling Cepat (2 Detik):** Mempercepat polling native background menjadi 2 detik untuk respon instan dari HP Orang Tua ke HP Anak. | QA #11 (Current) |

---

## 5. PENUTUP & KESIMPULAN

Dokumen BRD Versi 1.0.12 ini merangkum seluruh evolusi fungsional, arsitektural, dan keamanan aplikasi Fatherhood (FH) yang telah teruji melalui 11 tahapan *Quality Assurance* (QA) intensif. Aplikasi telah bertransformasi dari prototipe kuis interupsi sederhana menjadi sistem Mobile Device Management (MDM) ramah keluarga yang tangguh, aman dari berbagai upaya bypass anak, adil dalam perhitungan waktu layar aktif (*Fairplay Session*), dan terintegrasi secara real-time antar perangkat orang tua dan anak.

Dokumen ini menjadi acuan tunggal (*single source of truth*) bagi pengembang, penguji (QA), dan pemangku kepentingan untuk pengembangan fitur serta pemeliharaan versi Fatherhood di masa mendatang.
