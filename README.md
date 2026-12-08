# Stayloka TV

Aplikasi Android TV untuk TV kamar. Servernya modul Odoo `stayloka`; kontrak API di `docs/API_TV.md` pada modul itu.

## Tahap
1. **Selesai:** setelan server, pendaftaran, kode pemasangan, pantau status, layanan tidak tersedia.
2. **Selesai:** Beranda, Informasi Hotel (daftar dan detail), daftar Kanal TV, branding hotel, tampil tanpa jaringan.
3. Detak dan perintah (`sambut`, `hapus_tamu`, `muat_ulang`).
4. Memutar kanal dan video latar.

## Menjalankan
```
flutter test
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
adb connect <ip-tv> && adb install -r build/app/outputs/flutter-apk/app-release.apk
```
APK rilis masih ditandatangani kunci debug; buat kunci sendiri sebelum dibagikan ke hotel.

Setelan server dari layar mana saja: tombol Menu, atau remote ▲ ▲ ▼ ▼ ◀ ▶.
Tepat setelah aplikasi dibuka, Android bisa menelan tekanan panah pertama; ulangi urutannya sekali.

Setelan hanya berisi alamat server. Kolom database muncul untuk alamat jaringan lokal saja
(server internet memilih database dari domainnya).

## Konten
Konfigurasi diambil bila `versi_terbit` berubah, disimpan bersama gambarnya di folder pribadi aplikasi
(`lib/src/gudang.dart`), dan dihapus saat TV dilepas atau server diganti.
Tombol Kembali diabaikan di Beranda.

## Brand
Logo, warna, dan huruf mengikuti Brand Kit v1: `lib/src/logo.dart`, `lib/src/tema.dart`, `assets/fonts/` (Plus Jakarta Sans, OFL).
Ikon aplikasi dan banner TV dibuat dari `stayloka-ikon.svg`.

Uji terhadap Odoo lokal: lihat `test/ujung_ke_ujung_test.dart`.
