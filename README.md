![Stayloka TV: aplikasi Android TV untuk TV kamar](docs/banner.png)

# Stayloka TV

Aplikasi Android TV untuk TV kamar hotel, villa, dan penginapan. TV menyambut tamu atas nama properti,
menampilkan kanal dan informasi, menerima pesan dari resepsionis, dan mengirim permintaan layanan kamar.

- Versi sekarang: **0.12.0** (`pubspec.yaml` dan `lib/src/pengendali.dart` berisi nomor yang sama).
- Application ID: `id.stayloka.tv`. Dibuat dengan Flutter, untuk Android TV / Google TV (tanpa layar sentuh).
- Servernya modul Odoo **`stayloka`** (https://github.com/rofianto507/stayloka). Kontrak API ada di
  `docs/API_TV.md` pada modul itu.
- Tampilan mengikuti Brand Kit Stayloka v1: "Sambut tamu di setiap layar."

## Yang bisa dilakukan

| Fitur | Keterangan |
|---|---|
| Pemasangan lewat kode | TV menampilkan kode 6 karakter; owner atau pengelola memasukkannya di CMS dan memilih kamar. |
| Beranda | Kanal TV dan informasi properti (fasilitas, restoran, wisata, promo), logo, warna, dan latar milik properti. |
| Sambutan tamu | Saat check-in, TV menyapa tamu dengan namanya. Nama hanya ada di memori selama sambutan tampil dan hilang saat check-out. |
| Pesan resepsionis | Pesan pribadi ke satu kamar atau pengumuman ke semua TV. Tampil sampai tamu menekan OK. |
| Layanan kamar | Tamu memilih layanan (handuk, bersih-bersih, dan lainnya) dari remote; resepsionis mendapat pemberitahuan. |
| Dua bahasa | Indonesia dan Inggris. Bahasa awal dari check-in; tamu bisa menggantinya dengan tombol ID/EN sampai check-out. |
| Cuaca | Prakiraan cuaca BMKG di pojok kanan atas, disembunyikan bila data usang atau tidak ada. |
| Detail dengan QR | Foto, teks, dan kode QR untuk melanjutkan di ponsel tamu. Ada juga teks berjalan di Beranda. |
| Latar | Gambar, video MP4 (H.264), atau slide beberapa gambar (8 detik per gambar). |
| Kanal | IPTV diputar di aplikasi; aplikasi lain, input HDMI, dan siaran tuner dibuka di luar (tabel di bawah). |
| Tanpa jaringan | Konfigurasi terakhir dan gambarnya disimpan, jadi TV tetap tampil bila internet putus. |
| Buka otomatis | Aplikasi terbuka sendiri saat TV menyala (butuh izin sekali per TV). |

## Tampilan

Contoh tampilan di TV 1920×1080 (nama properti dan isi teks hanyalah contoh rekaan).

| Beranda | Sambutan tamu |
|---|---|
| ![Beranda: kanal TV dan informasi hotel](docs/screenshots/beranda.jpg) | ![Sambutan dengan nama tamu](docs/screenshots/sambutan.jpg) |

| Layanan kamar | Pesan resepsionis |
|---|---|
| ![Layanan kamar dari remote](docs/screenshots/layanan-kamar.jpg) | ![Pesan dari resepsionis](docs/screenshots/pesan.jpg) |

| Detail dengan kode QR |
|---|
| ![Detail informasi dengan kode QR](docs/screenshots/detail-qr.jpg) |

Foto di dalam tangkapan layar berasal dari Wikimedia Commons (CC0 atau domain publik).

## Riwayat tahap

1. Setelan server, pendaftaran, kode pemasangan, pantau status, layar layanan tidak tersedia.
2. Beranda, informasi (daftar dan detail), daftar kanal, branding, tampil tanpa jaringan.
3. Detak dan perintah (`sambut`, `hapus_tamu`, `muat_ulang`), layar sambutan.
4. Memutar kanal, video latar, PIN setelan.
5. Slide gambar latar, kode QR pada konten, teks berjalan, buka otomatis saat TV menyala (0.5 sampai 0.8).
6. Perbaikan di TV asli (0.8.1 sampai 0.8.7): video latar dilepas saat aplikasi tertutup, Impeller dimatikan, tombol Home menutup PIN dan Setelan.
7. Pesan resepsionis (0.9.0), aplikasi pada kanal dengan `simpan_akun` (0.9.1).
8. Layanan kamar (0.10.x), bahasa tamu (0.11.0), cuaca BMKG (0.12.0).

## Kebutuhan

- Flutter SDK dengan Dart `^3.12.2`.
- Perangkat: Android TV atau Google TV, atau TV biasa dengan kotak Android. Diuji di emulator
  `Television_1080p_API_36` dan satu TV asli (Google TV, RAM 1 GB, Android 14).
- Server Stayloka (modul Odoo) yang bisa dijangkau dari TV lewat internet atau jaringan lokal.
- Paket yang dipakai: `http`, `flutter_secure_storage`, `shared_preferences`, `crypto`, `video_player`, `qr_flutter`.

## Menjalankan

```
flutter pub get
flutter analyze
flutter test
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
adb connect <ip-tv> && adb install -r build/app/outputs/flutter-apk/app-release.apk
```

APK rilis masih ditandatangani kunci debug. Buat kunci sendiri sebelum dibagikan ke hotel atau diunggah ke Play Store.
Kunci itu jangan pernah dimasukkan ke repositori (repo ini publik).

Mengubah versi: ganti `versiApp` di `lib/src/pengendali.dart` dan `version` di `pubspec.yaml`.

## Setelan

Setelan server dibuka dari layar mana saja: tombol Menu, atau remote ▲ ▲ ▼ ▼ ◀ ▶.
Tepat setelah aplikasi dibuka, Android bisa menelan tekanan panah pertama; ulangi urutannya sekali.

- Isinya hanya **alamat server**. Kolom database muncul untuk alamat jaringan lokal saja
  (server internet memilih database dari nama domainnya).
- Setelan dijaga **PIN** yang diatur per properti di CMS (**Branding → Keamanan TV**).
  Lima kali salah mengunci layar PIN selama 1 menit.
- Di menu Setelan ada tombol **Buka otomatis**, pilihan video latar, dan **Setelan TV** (membuka setelan Android).
- Tombol Home menutup layar PIN dan Setelan. Tombol Kembali diabaikan di layar tamu.

## Buka otomatis saat TV menyala

Sekali per TV: buka Setelan → **Buka otomatis** → beri izin "tampil di atas aplikasi lain" (Android 10+
mensyaratkannya; aplikasi tidak menggambar apa pun di atas aplikasi lain). Bila TV tidak menyediakan layar
izinnya, aktifkan lewat komputer:

```
adb shell appops set id.stayloka.tv SYSTEM_ALERT_WINDOW allow
```

Buka aplikasinya minimal sekali sesudah dipasang; Android tidak menjalankan aplikasi yang belum pernah dibuka.
Tombol Home tetap keluar ke beranda Android, kecuali diatur seperti di bawah.

## Tombol Home kembali ke Stayloka (percobaan)

Masih diuji di AQUA AQT32A80GX; jangan dipasang di TV mitra sebelum dinyatakan berhasil.
Beranda Google TV dan layar cadangannya dinonaktifkan:

```
adb shell pm disable-user --user 0 com.google.android.apps.tv.launcherx
adb shell pm disable-user --user 0 com.google.android.tungsten.setupwraith
adb shell cmd package set-home-activity id.stayloka.tv/id.stayloka.stayloka_tv.MainActivity
```

Setelah itu tombol roda gigi remote bisa tidak merespons. Jalan keluar teknisi: menu Setelan Stayloka
(Menu atau ▲ ▲ ▼ ▼ ◀ ▶, lalu PIN) → **Setelan TV**.

Mengembalikan:

```
adb shell pm enable com.google.android.apps.tv.launcherx
adb shell pm enable com.google.android.tungsten.setupwraith
```

## Cara kerja

**Konten.** Konfigurasi diambil bila `versi_terbit` berubah, disimpan bersama gambarnya di folder pribadi aplikasi
(`lib/src/gudang.dart`), dan dihapus saat TV dilepas atau server diganti. Properti menerbitkan perubahan
dengan tombol **Terbitkan ke TV** di CMS.

**Perintah.** Setelah terpasang, TV memanggil `/detak` tiap 60 detik dan menjalankan perintah dari server.
Perintah yang belum dilaporkan dikirim ulang, jadi TV mengenali perintah lewat `id` supaya tidak dijalankan dua kali.

| Perintah | Isi |
|---|---|
| `sambut` | Menampilkan sambutan dengan nama tamu. Bertahan sampai OK ditekan; ditunda saat TV siaga. |
| `pesan` | Menampilkan pesan resepsionis. Pesan untuk tamu yang sudah check-out tidak ditampilkan ke tamu berikutnya. |
| `hapus_tamu` | Menghapus data tamu di TV saat check-out dan melapor ke server. |
| `muat_ulang` | Mengambil konfigurasi terbaru. |

`hapus_tamu` dilaporkan **gagal** bila ada kanal berjenis aplikasi: Android tidak mengizinkan aplikasi biasa
menghapus data aplikasi lain, jadi front desk perlu keluar akun lewat TV. Kanal aplikasi yang tidak menyimpan akun
tamu ditandai `simpan_akun` di CMS.

**Layanan kamar.** Daftar layanan ikut konfigurasi. Permintaan dikirim ke server saat tamu menekan OK; bila tidak
sampai, tamu diminta menghubungi resepsionis. Status permintaan hanya disimpan di memori.

**Bahasa.** Semua teks yang dibaca tamu mengikuti bahasa tamu (tanggal, jam, dan salam bawaan ikut).
Isian admin (kategori, konten, kanal, salam sendiri) tampil apa adanya. Layar teknisi tetap berbahasa Indonesia.

## Kanal

| Sumber | Yang terjadi saat OK ditekan |
|---|---|
| `iptv` | Diputar penuh layar (http/https/HLS, udp, rtsp, rtmp; rtp dibaca sebagai udp). ▲▼ pindah kanal. |
| `aplikasi` | Membuka aplikasi Android itu. |
| `hdmi` | Pindah ke input HDMI lewat Android TV Input Framework (tergantung TV). |
| `tuner` | Membuka aplikasi siaran TV bawaan; nomor kanal dipilih di sana. |

## Izin Android dan data

| Izin | Untuk apa |
|---|---|
| `INTERNET` | Berhubungan dengan server Stayloka dan memutar kanal IPTV. |
| `CHANGE_WIFI_MULTICAST_STATE` | Kanal multicast (udp/rtp) di jaringan lokal. |
| `RECEIVE_BOOT_COMPLETED` | Membuka aplikasi saat TV menyala. |
| `SYSTEM_ALERT_WINDOW` | Hanya agar Android mengizinkan buka otomatis; tidak menggambar di atas aplikasi lain. |

- Tanpa layar sentuh (`leanback`, `touchscreen` tidak wajib).
- Data yang dikirim ke server: ID perangkat, model, versi aplikasi, dan hasil perintah. Token perangkat disimpan
  terenkripsi di TV dan di server hanya berupa hash.
- Nama tamu tidak disimpan di TV, hanya di memori selama tampil. Tidak ada pelacak iklan atau analitik pihak ketiga.
- Kebijakan privasi lengkap: halaman `/privasi` pada situs Stayloka.

## Struktur kode

```
lib/src/
  api.dart            klien HTTP ke server
  pengendali.dart     keadaan aplikasi: pendaftaran, detak, perintah, layanan kamar
  konfigurasi.dart    isi konfigurasi terbit (skema 1), kanal, konten, cuaca
  model.dart          model data dari API
  bahasa.dart         teks Indonesia/Inggris dan format tanggal
  layar*.dart         layar tamu, setelan, dan PIN
  slide.dart, video.dart, berjalan.dart   latar slide, latar video, teks berjalan
  gudang.dart, penyimpanan.dart           simpanan konten dan setelan
  perangkat.dart      membuka aplikasi, HDMI, dan tuner
  tema.dart, logo.dart                     brand
test/                 tes unit dan tes ujung ke ujung (ujung_ke_ujung_test.dart memakai Odoo lokal)
```

## Brand

Logo, warna, dan huruf mengikuti Brand Kit v1: `lib/src/logo.dart`, `lib/src/tema.dart`, `assets/fonts/`
(Plus Jakarta Sans, lisensi OFL di `assets/fonts/OFL.txt`). Ikon aplikasi dan banner TV dibuat dari `stayloka-ikon.svg`.

## Yang belum

- Belum diuji: udp/rtp/rtsp/rtmp, HDMI, dan tuner di TV asli.
- Kunci tanda tangan APK sendiri dan penerbitan ke Play Store.
- Opsi mematikan "Powered by Stayloka" untuk paket premium belum ada di API.

Dikembangkan oleh Cv Sel Studio.
