# Fatherhood (FH) 🛡️📱
> **Slogan**: *"Quiz First, Play More"*  
> **Production**: **F_E_W Production**

Aplikasi Mobile Device Management (MDM) Screen-Time Interceptor edukatif yang dirancang untuk membantu orang tua memanage dan menyeimbangkan aktivitas penggunaan gadget anak (bermain game / menonton YouTube) dengan pembelajaran interaktif berbasis kuis berkala.

---

## 🌟 Fitur Utama

### 1. 🔐 Login & Autentikasi Menarik (Full Colour)
- Antarmuka ceria, penuh warna, dan modern dengan highlight identitas aplikasi.
- Quick profile switcher chip untuk kemudahan pengujian demo.
- Identifikasi otomatis peran pengguna: **Anak** atau **Orang Tua**.

### 2. 👥 Master User (Manajemen Pengguna)
Manajemen pengguna lengkap dengan atribut:
- `ID`, `NAMA`, `USERNAME`, `ID_ORTU1`, `ID_ORTU2`, `EMAIL`, `ROLE`, `PASSWORD`, `USIA`
- Akun bawaan (Pre-seeded):
  | ID | Nama | Username | Role | Usia | Email | Password |
  |---|---|---|---|---|---|---|
  | `F0001` | Dhirash Raiseiya S | `dhirash.sanofela` | Anak | 6 | `raiseiyasanofela17@gmail.com` | `Dhirash123@` |
  | `F0002` | Dhevranzo Rafazya S | `dhevranzo.sanofela` | Anak | 8 | `dhevranzo.sanofela24@gmail.com` | `Ndhev123@` |
  | `F0003` | F_E_W | `febrioertianto` | Orang Tua | - | `febrioertianto@gmail.com` | `Ayah123@` |
  | `F0004` | Buna Bela | `begabriella` | Orang Tua | - | `begabriella@gmail.com` | `Bunda123@` |

### 3. 📚 Master Question (Bank Soal 6 Mata Pelajaran)
- Kuis pilihan ganda otomatis sesuai klasifikasi umur anak (Usia 6 thn / Kelas 1 SD dan Usia 8 thn / Kelas 2-3 SD).
- 6 Mata Pelajaran Lengkap:
  1. **Matematika** 📐
  2. **Bahasa Inggris** 🔤
  3. **Pendidikan Kewarganegaraan (PKN)** 🇮🇩
  4. **Bahasa Arab** 🕌
  5. **Science** 🔬
  6. **Ilmu Pengetahuan Alam (IPA)** 🌿
- Pertanyaan dan urutan pilihan jawaban diacak (*randomized*) pada tiap sesi.
- Fitur edukasi *"Tahukah Kamu?"* berisi fakta menarik dan penjelasan konsep di setiap soal.
- Orang tua dapat menambah, mengedit, dan menghapus soal khusus untuk anak.

### 4. ⚙️ Set Up Question & MDM Settings
- **Jumlah Pertanyaan**: Pengaturan slider dari 5 s.d. 20 pertanyaan per sesi.
- **Mata Pelajaran Aktif**: Checkbox multi-select untuk memilih kombinasi mata pelajaran yang ingin diujikan.
- **Interval Screen Time**: Frekuensi waktu jeda bermain gadget anak (15, 30, 45, 60, 90 menit) sebelum layar diinterupsi oleh kuis.
- **Standar Evaluasi Nilai Kelulusan (Skala 10 - 100)**:
  - `10 – 60`: *"Kamu Perlu Belajar Lebih Giat"* (Wajib ulangi quiz baru, device tetap terkunci)
  - `61 – 79`: *"Sedikit lagi kamu berhasil"* (Wajib ulangi quiz baru, device tetap terkunci)
  - `80 – 100`: *"Yeaayy Kamu Cerdas"* (Device terbuka, anak dapat melanjutkan aktivitas bermain)

### 5. 🛡️ Manage Device & MDM Interceptor
- Layar interupsi kuis otomatis terkunci ketika waktu screen time habis.
- Anak tidak dapat keluar dari kuis hingga nilai kuis memenuhi syarat kelulusan (>= 80) atau menggunakan kode bypass Free Space dari orang tua.
- Efek animasi konfeti dan perayaan ketika anak lulus kuis.

### 6. 🔑 Free Space Akses (Bypass Flow Berizin Orang Tua)
Mekanisme bypass darurat dengan pengawasan orang tua:
1. **Permintaan Anak**: Anak meminta kode Free Space di aplikasinya. Dilengkapi proteksi anti-bruteforce (maksimal 3x request per sesi, dengan cooldown 15 menit).
2. **Kirim OTP Otomatis**: Sistem men-generate 4 digit kode OTP dan mengirimkannya ke email orang tua melalui SMTP Gmail (`fatherhoodofficial24@gmail.com`). Kode berlaku selama **2 menit**.
3. **Pengesahan Orang Tua**: Orang tua menerima 4 digit kode, menentukan durasi tambahan bermain (menit), dan men-submit pengesahan pada aplikasi role Orang Tua.
4. **Pembukaan Akses**: Anak memasukkan 4 digit kode pada aplikasinya untuk membuka akses bermain sesuai durasi yang telah disahkan orang tua.

---

## 🚀 Cara Menjalankan Aplikasi

### Menjalankan di Browser (Web)
```bash
flutter run -d chrome
```
Atau serve hasil build:
```bash
npx serve -s build/web -p 8088
```
Buka browser pada: `http://localhost:8088`

### Menjalankan di Android
Pastikan emulator atau device Android terhubung via USB debugging:
```bash
flutter run
```

### Build APK Android
```bash
flutter build apk --release
```
File APK output akan berada di: `build/app/outputs/flutter-apk/app-release.apk`

---

## 🛠️ Tech Stack & Dependencies
- **Framework**: Flutter 3.13.6 (Dart 3.1.3)
- **Local Storage**: SharedPreferences with robust JSON serialization
- **SMTP Emailing**: Mailer (Gmail SMTP SSL/TLS)
- **Design & Typography**: Google Fonts (Poppins), Material 3, Custom Particle Celebration Engine
- **Branding**: F_E_W Production
