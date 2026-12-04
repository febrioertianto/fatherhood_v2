# HANDOFF PROMPT — FATHERHOOD v2.0.0 (MULTI-USER CLOUD EDITION)

Salin dan paste prompt di bawah ini ke **Conversation Baru** setelah Anda membuka folder `d:\Data Pribadi\PROJECT APP\Fatherhood\Fatherhood_v2`:

---

```text
Halo! Saya ingin melanjutkan pengembangan aplikasi **Fatherhood** ke **Versi 2.0.0** di workspace ini (`Fatherhood_v2`).

### Konteks Project Base (Warisan dari v1.0.12):
- Repo ini merupakan hasil copy bersih dari Fatherhood v1.0.12 (MDM Kiosk Enforcer, Fairplay Active Screen Timer, Anti-Cheat 126+ soal, Zero-Delay Lock, FullScreenIntent, Impenetrable Overlay, Hardware Mute & Audio Focus untuk YouTube PiP, BootReceiver, Anti Re-Lock Guard).
- Nama Aplikasi tetap **Fatherhood**.
- `applicationId` Android sudah diubah menjadi `com.fewproduction.fatherhood.v2` (agar bisa diinstall berbarengan dengan v1 untuk testing).
- `pubspec.yaml` sudah diset ke `version: 2.0.0+1` dan sudah terpasang `firebase_core`, `firebase_auth`, serta `cloud_firestore`.
- Project Firebase sudah disiapkan di: `https://console.firebase.google.com/project/fatherhood-f8ad5/overview`

### Target Arsitektur Fatherhood v2.0.0:
1. **Registrasi & Autentikasi Orang Tua (Firebase Auth):**
   - Orang tua dapat mendaftar dan login menggunakan alamat Email + Password.
2. **Manajemen Profil Keluarga & Pairing Anak:**
   - Orang tua dapat menambahkan profil anak (Nama, Usia, Grade) di dalam akun keluarganya.
   - HP Anak tidak perlu email sendiri: cukup login menggunakan **Family Pairing Code** (atau QR) dari akun Orang Tua.
3. **Cloud Firestore Multi-Tenant (`family_id`):**
   - Mengganti topik global `ntfy.sh` menjadi komunikasi real-time per `family_id` dan `child_id` (untuk perintah *"Kunci Kuis Sekarang"*, update sisa waktu, dan pengesahan *"Free Space"*).
4. **Bank Soal Hybrid (`is_public` vs `private`):**
   - Soal default kurikulum (sesuai usia anak) berstatus `is_public: true` dan bisa diakses oleh semua user anak sesuai usianya.
   - Soal kustom buatan orang tua berstatus `is_public: false` dengan `family_id` tertentu, sehingga **hanya tampil untuk anak dari orang tua tersebut** dan tidak tertukar ke keluarga lain.
   - Tetap memiliki local cache (offline-first) agar kuis tetap berjalan meski sinyal anak terputus.

### Tugas Pertama Kita di Conversation Ini:
1. Cek apakah file `google-services.json` sudah ada di `android/app/` (jika belum, pandu saya sebentar untuk mendownloadnya dari Firebase Console `fatherhood-f8ad5` dengan package name `com.fewproduction.fatherhood.v2`).
2. Inisialisasi `Firebase.initializeApp()` di `lib/main.dart`.
3. Rancang skema koleksi Cloud Firestore (`families`, `children`, `questions`, `commands`, `quiz_history`) beserta Firestore Security Rules-nya, lalu mulai bangun alur Registrasi Email Orang Tua & Family Pairing!
```
