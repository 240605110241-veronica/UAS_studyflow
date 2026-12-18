# Panduan StudyFlow UAS

## Perubahan dari UTS

Versi UTS memakai data contoh. Versi UAS menambahkan akun pengguna Firebase, penyimpanan jadwal belajar online di Cloud Firestore, CRUD jadwal, profil yang bisa diedit, halaman Fokus, ringkasan progres yang mengikuti data akun, serta pengingat notifikasi lokal. Antarmuka diperbarui dengan warna cerah, kartu pastel, ilustrasi kecil, dan tulisan yang lebih santai.

## Menyiapkan Firebase (sekali saja)

1. Buka [Firebase Console](https://console.firebase.google.com/) dan buat proyek baru.
2. Di **Authentication > Sign-in method**, aktifkan **Email/Password**.
3. Di **Firestore Database**, buat database baru. Untuk lokasinya pilih lokasi terdekat yang tersedia.
4. Buka terminal pada folder utama `studyflow`.
5. Pastikan Firebase CLI sudah terpasang dan masuk dengan akun Google: `firebase login`. Instalasi Firebase CLI dapat dilakukan lewat npm atau installer resmi Firebase CLI; Python tidak diperlukan.
6. Pasang FlutterFire CLI sekali: `dart pub global activate flutterfire_cli`.
7. Hubungkan aplikasi ke proyek Firebase: `dart pub global run flutterfire_cli:flutterfire configure`. Pilih proyek yang dibuat dan platform Android. Package Android aplikasi ini adalah `com.example.studyflow`.
8. Di Firebase Console, buka **Firestore Database > Rules**, tempel isi file `firestore.rules` dari proyek ini, lalu tekan **Publish**.
9. Kembali ke terminal proyek dan jalankan `flutter pub get`, kemudian `flutter run`.

Perintah configure mengganti `lib/firebase_options.dart` contoh dengan konfigurasi milik proyekmu. File ini diperlukan agar aplikasi dapat tersambung ke Firebase. Tidak perlu menjalankan server Python.

## Fitur aplikasi

1. Daftar, masuk, ubah nama profil, minta perubahan email dengan tautan verifikasi, dan keluar memakai Firebase Authentication.
2. Jadwal tersimpan di `users/{uid}/tasks` pada Cloud Firestore, terpisah untuk setiap akun.
3. Jadwal dapat ditambah, diubah, dihapus, ditandai selesai, dan diberi notifikasi lokal.
4. Ringkasan menampilkan progres dan agenda dari jadwal akun yang sedang masuk.
5. Halaman Fokus menyediakan timer belajar; total menit hari ini disimpan lokal per akun pada perangkat.

## Demo dan laporan

1. Daftar akun, buat beberapa jadwal, ubah salah satunya, tandai selesai, dan hapus satu jadwal.
2. Buka menu profil untuk mengubah nama. Perubahan email meminta kata sandi saat ini dan tautan verifikasi ke email baru.
3. Masuk dengan akun lain untuk menunjukkan jadwal pengguna tidak bercampur.
4. Tunjukkan data akun dan dokumen jadwal di Firebase Console.
5. Coba timer Fokus dan aktifkan pengingat jika izin notifikasi tersedia.
6. Pada laporan, jelaskan perubahan dari data contoh UTS menjadi akun Firebase Authentication dan penyimpanan online Cloud Firestore. Tambahkan diagram sederhana struktur `users/{uid}/tasks`, aturan akses Firestore, tangkapan layar halaman, dan hasil demo.

File aturan Firestore membatasi setiap akun agar hanya membaca dan mengubah profil serta jadwal di bawah UID miliknya. Jangan mengganti aturan ini dengan akses publik.
