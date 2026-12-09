# Stayloka TV

Aplikasi Android TV untuk TV kamar. Servernya modul Odoo `stayloka`; kontrak API di `docs/API_TV.md` pada modul itu.

## Tahap
1. **Selesai:** setelan server, pendaftaran, kode pemasangan, pantau status, layanan tidak tersedia.
2. **Selesai:** Beranda, Informasi Hotel (daftar dan detail), daftar Kanal TV, branding hotel, tampil tanpa jaringan.
3. **Selesai:** detak dan perintah (`sambut`, `hapus_tamu`, `muat_ulang`), layar sambutan.
4. **Selesai:** memutar kanal, video latar, PIN setelan.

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

## Konten
Konfigurasi diambil bila `versi_terbit` berubah, disimpan bersama gambarnya di folder pribadi aplikasi
(`lib/src/gudang.dart`), dan dihapus saat TV dilepas atau server diganti.
Tombol Kembali diabaikan di Beranda.

## Perintah
Setelah terpasang TV memanggil `/detak` tiap 60 detik. Nama tamu hanya ada di memori selama sambutan tampil.
`hapus_tamu` dilaporkan **gagal** bila ada kanal berjenis aplikasi: Android tidak mengizinkan aplikasi biasa
menghapus data aplikasi lain, jadi front desk perlu keluar akun lewat TV.

## Kanal
| Sumber | Yang terjadi saat OK ditekan |
|---|---|
| `iptv` | Diputar penuh layar (http/https/HLS, udp, rtsp, rtmp; rtp dibaca sebagai udp). ▲▼ pindah kanal. |
| `aplikasi` | Membuka aplikasi Android itu |
| `hdmi` | Pindah ke input HDMI lewat Android TV Input Framework (tergantung TV) |
| `tuner` | Membuka aplikasi siaran TV bawaan; nomor kanal dipilih di sana |

PIN setelan diatur per hotel di CMS (**Branding → Keamanan TV**). Video latar bisa dimatikan di layar setelan.

## Brand
Logo, warna, dan huruf mengikuti Brand Kit v1: `lib/src/logo.dart`, `lib/src/tema.dart`, `assets/fonts/` (Plus Jakarta Sans, OFL).
Ikon aplikasi dan banner TV dibuat dari `stayloka-ikon.svg`.

Uji terhadap Odoo lokal: lihat `test/ujung_ke_ujung_test.dart`.
