# Stayloka TV

Aplikasi Android TV untuk TV kamar. Servernya modul Odoo `stayloka`; kontrak API di `docs/API_TV.md` pada modul itu.

## Tahap
1. **Selesai:** setelan server, pendaftaran, kode pemasangan, pantau status, layanan tidak tersedia.
2. Beranda, Informasi Hotel, daftar Kanal TV (`/konfigurasi`, `/media`).
3. Detak dan perintah (`sambut`, `hapus_tamu`, `muat_ulang`).
4. Memutar kanal.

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

## Brand
Logo, warna, dan huruf mengikuti Brand Kit v1: `lib/src/logo.dart`, `lib/src/tema.dart`, `assets/fonts/` (Plus Jakarta Sans, OFL).
Ikon aplikasi dan banner TV dibuat dari `stayloka-ikon.svg`.

Uji terhadap Odoo lokal: lihat `test/ujung_ke_ujung_test.dart`.
