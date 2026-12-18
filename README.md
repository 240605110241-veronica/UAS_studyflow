# StudyFlow

StudyFlow adalah aplikasi planner belajar Flutter dengan autentikasi Firebase, jadwal online Cloud Firestore, timer Fokus, dan pengingat notifikasi lokal.

## Fitur

- Daftar, masuk, profil pengguna, dan keluar akun.
- Ubah nama profil; perubahan email memakai tautan verifikasi.
- Jadwal belajar online per akun dengan tambah, ubah, hapus, dan status selesai.
- Ringkasan agenda dan progres berdasarkan jadwal pengguna.
- Timer Fokus dengan pencatatan menit belajar harian di perangkat.
- Pengingat lokal dan antarmuka yang diperbarui.
- Antarmuka pastel ceria dengan kartu warna-warni dan ilustrasi kecil.

## Menjalankan aplikasi

1. Ikuti langkah penyiapan Firebase pada [PANDUAN_UAS.md](PANDUAN_UAS.md). Penyiapan ini perlu dilakukan sekali untuk proyek Firebase milikmu.
2. Jalankan `flutter pub get`.
3. Jalankan aplikasi di emulator atau perangkat Android dengan `flutter run`.

Aplikasi terhubung langsung ke Firebase; tidak memerlukan server Python. Aturan akses Firestore ada di [firestore.rules](firestore.rules).
