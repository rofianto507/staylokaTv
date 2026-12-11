import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/bahasa.dart';
import 'package:stayloka_tv/src/berjalan.dart';
import 'package:stayloka_tv/src/konfigurasi.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';
import 'package:stayloka_tv/src/slide.dart';
import 'package:stayloka_tv/src/sorot.dart';

import 'tiruan.dart';

void main() {
  Future<Pengendali> buka(
    WidgetTester tester, {
    Size ukuran = const Size(960, 540),
    String bahasa = 'id',
    void Function(Map<String, dynamic>)? ubah,
  }) async {
    tester.view.physicalSize = ukuran;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = ServerTiruan()..terbit(1);
    // Tanpa gambar: berkas sungguhan tidak dimuat di dalam testWidgets
    final konfigurasi = ServerTiruan.contohKonfigurasi();
    (konfigurasi['branding'] as Map)['gambar_latar'] = null;
    (konfigurasi['branding'] as Map)['bahasa'] = bahasa;
    ubah?.call(konfigurasi);
    server.terbit(1, konfigurasi: konfigurasi);
    final simpanan = SimpananMemori()
      ..setelan = Setelan.bawaan
      ..token = 'tok';
    final p = server.pengendali(simpanan);
    await tester.pumpWidget(AplikasiStayloka(pengendali: p, jam: () => DateTime.utc(2026, 12, 8, 3, 5)));
    await tester.runAsync(p.mulai);
    // Teks berjalan tidak pernah "selesai", jadi tidak ditunggu sampai diam
    if ((konfigurasi['branding'] as Map)['teks_berjalan'] == null) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }
    return p;
  }

  Future<void> tutup(WidgetTester tester, Pengendali p) async {
    await tester.pumpWidget(const SizedBox());
    p.dispose();
    await tester.runAsync(p.gudang.kosongkan);
  }

  Future<void> tekan(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pumpAndSettle();
  }

  Future<void> kembali(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Teks di dalam kartu yang sedang difokus.
  String fokus(WidgetTester tester) {
    final konteks = FocusManager.instance.primaryFocus?.context;
    final sorot = konteks?.findAncestorWidgetOfExactType<Sorot>();
    if (sorot == null) return '';
    return tester
        .widgetList<Text>(find.descendant(of: find.byWidget(sorot), matching: find.byType(Text)))
        .map((t) => t.data ?? '')
        .join('|');
  }

  for (final ukuran in const [Size(960, 540), Size(1280, 720), Size(1920, 1080), Size(1280, 800)]) {
    testWidgets('beranda, daftar, detail muat di ${ukuran.width.toInt()}x${ukuran.height.toInt()}', (tester) async {
      final p = await buka(tester, ukuran: ukuran);
      expect(find.text('Hotel Uji Stayloka'), findsOneWidget);
      expect(find.text('Jl. Uji No. 1, Samosir'), findsNothing, reason: 'alamat diganti nomor kamar');
      expect(find.text('10.05'), findsOneWidget, reason: 'WIB');
      expect(find.text('Kamar 101'), findsOneWidget);
      expect(find.text('Selasa, 8 Desember'), findsOneWidget);
      expect(find.textContaining('Uji-Guest  ·  sandi-tamu', findRichText: true), findsOneWidget);
      expect(find.text('Kosong'), findsNothing);
      await tekan(tester, LogicalKeyboardKey.arrowDown);
      await tekan(tester, LogicalKeyboardKey.select);
      expect(find.text('Informasi Hotel'), findsOneWidget);
      expect(find.text('Kolam Renang'), findsOneWidget);
      await tekan(tester, LogicalKeyboardKey.arrowRight);
      await tekan(tester, LogicalKeyboardKey.select);
      expect(find.text('FASILITAS  ·  1 / 4'), findsOneWidget);
      await tutup(tester, p);
    });
  }

  test('konfigurasi slide: sidik berurutan, ikut diunduh, kosong bila tidak ada', () {
    final isi = ServerTiruan.contohKonfigurasi();
    expect(Konfigurasi.dariJson(isi).slideLatar, isEmpty);
    final kedua = 'a' * 40;
    (isi['branding'] as Map)['latar_slide'] = [
      {'sha1': ServerTiruan.sidik},
      {'sha1': kedua},
      {'sha1': '../rusak'},
    ];
    final k = Konfigurasi.dariJson(isi);
    expect(k.slideLatar, [ServerTiruan.sidik, kedua]);
    expect(k.media, containsAll([ServerTiruan.sidik, kedua]));
  });

  testWidgets('slide latar berganti tiap 8 detik dan kembali ke awal', (tester) async {
    final berkas = [File('satu.jpg'), File('dua.jpg'), File('tiga.jpg')];
    await tester.pumpWidget(MaterialApp(home: SlideLatar(berkas)));
    Finder gambar(String nama) => find.byKey(ValueKey(nama));
    expect(gambar('satu.jpg'), findsOneWidget);
    expect(gambar('dua.jpg'), findsNothing);
    await tester.pump(lamaSlide);
    await tester.pump(lamaPudar ~/ 2);
    expect(gambar('satu.jpg'), findsOneWidget, reason: 'masih di bawah selama memudar');
    expect(gambar('dua.jpg'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(gambar('satu.jpg'), findsNothing);
    for (final nama in ['tiga.jpg', 'satu.jpg']) {
      await tester.pump(lamaSlide);
      await tester.pumpAndSettle();
      expect(gambar(nama), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('detail: teks panjang bergaris gulir dan bergulir dengan tombol bawah', (tester) async {
    final p = await buka(tester);
    await tekan(tester, LogicalKeyboardKey.arrowDown);
    await tekan(tester, LogicalKeyboardKey.select);
    await tekan(tester, LogicalKeyboardKey.arrowRight);
    await tekan(tester, LogicalKeyboardKey.select);
    final garis = tester.widget<RawScrollbar>(find.byType(RawScrollbar));
    expect(garis.controller!.position.extentAfter, greaterThan(0));
    await tekan(tester, LogicalKeyboardKey.arrowDown);
    expect(garis.controller!.offset, greaterThan(0));
    await tutup(tester, p);
  });

  testWidgets('bahasa English: teks tamu diterjemahkan, isian admin tetap', (tester) async {
    final p = await buka(tester, bahasa: 'en');
    for (final isi in ['TV Channels', 'Hotel Information', 'Room 101', 'Tuesday, 8 December', '10:05', 'Fasilitas']) {
      expect(find.text(isi), findsOneWidget, reason: isi);
    }
    expect(find.text('4 items'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.text('Informasi Hotel'), findsNothing);
    await tekan(tester, LogicalKeyboardKey.arrowDown);
    await tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('to Home'), findsOneWidget);
    await tutup(tester, p);
  });

  test('salam bawaan diterjemahkan, salam admin tidak', () {
    expect(Teks.english.salam(salamBawaan), 'Welcome, {nama_tamu}');
    expect(Teks.english.salam('Horas, {nama_tamu}'), 'Horas, {nama_tamu}');
    expect(Teks.indonesia.salam(salamBawaan), salamBawaan);
    expect(Teks.dari(null), same(Teks.indonesia));
  });

  for (final denganFoto in [true, false]) {
    testWidgets('detail: kode QR tampil untuk konten bertautan, ${denganFoto ? 'dengan' : 'tanpa'} foto', (tester) async {
      final p = await buka(
        tester,
        ubah: (k) {
          final kolam = (k['konten'] as List).first as Map;
          kolam['tautan'] = 'https://wa.me/6281234567890';
          if (denganFoto) kolam['gambar'] = {'sha1': ServerTiruan.sidik};
        },
      );
      await tekan(tester, LogicalKeyboardKey.arrowDown);
      await tekan(tester, LogicalKeyboardKey.select);
      await tekan(tester, LogicalKeyboardKey.arrowRight);
      await tekan(tester, LogicalKeyboardKey.select);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('Pindai dengan ponsel Anda'), findsOneWidget);
      expect(tester.getRect(find.byType(QrImageView)).bottom, lessThanOrEqualTo(540));
      // Konten berikutnya tanpa tautan
      await tekan(tester, LogicalKeyboardKey.arrowRight);
      expect(find.byType(QrImageView), findsNothing);
      await tutup(tester, p);
    });
  }

  testWidgets('teks berjalan: bergerak ke kiri lalu mengulang', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(width: 600, child: TeksBerjalan('Sarapan 06.00', gaya: TextStyle(fontSize: 32))),
        ),
      ),
    );
    double kiri() => tester.getTopLeft(find.text('Sarapan 06.00')).dx;
    final awal = kiri();
    await tester.pump(const Duration(seconds: 2));
    expect(kiri(), closeTo(awal - 2 * lajuTeks, 2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('beranda dengan teks berjalan muat di layar', (tester) async {
    final p = await buka(tester, ubah: (k) => (k['branding'] as Map)['teks_berjalan'] = 'Pengumuman panjang. ' * 12);
    expect(find.byType(TeksBerjalan), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tutup(tester, p);
  });

  testWidgets('remote: baris kanal bergeser, OK pada kanal tidak berpindah layar', (tester) async {
    final p = await buka(tester);
    expect(fokus(tester), contains('Kanal Nomor 1'));
    for (var i = 0; i < 11; i++) {
      await tekan(tester, LogicalKeyboardKey.arrowRight);
    }
    expect(fokus(tester), contains('Kanal Nomor 12'));
    expect(tester.getRect(find.text('Kanal Nomor 12')).right, lessThanOrEqualTo(960));
    await tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('Kanal TV'), findsOneWidget);
    await tutup(tester, p);
  });

  testWidgets('remote: kategori, konten, detail, lalu Kembali bertahap; Beranda tidak bisa ditutup', (tester) async {
    final p = await buka(tester);
    await tekan(tester, LogicalKeyboardKey.arrowDown);
    await tekan(tester, LogicalKeyboardKey.arrowRight);
    expect(fokus(tester), contains('Restoran'));
    await tekan(tester, LogicalKeyboardKey.select);
    expect(fokus(tester), 'Restoran|1');
    expect(find.text('Sarapan Pagi'), findsOneWidget);

    // Fokus di rel mengganti isi kanan
    await tekan(tester, LogicalKeyboardKey.arrowUp);
    expect(fokus(tester), 'Fasilitas|4');
    expect(find.text('Sudah Lewat'), findsNothing);

    // Kanan ke kartu pertama; dari kolom pertama kiri kembali ke kategori yang dibuka
    await tekan(tester, LogicalKeyboardKey.arrowRight);
    expect(fokus(tester), startsWith('Kolam Renang'));
    await tekan(tester, LogicalKeyboardKey.arrowDown);
    expect(fokus(tester), startsWith('Ruang Anak'));
    await tekan(tester, LogicalKeyboardKey.arrowLeft);
    expect(fokus(tester), 'Fasilitas|4');

    await tekan(tester, LogicalKeyboardKey.arrowRight);
    await tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('FASILITAS  ·  1 / 4'), findsOneWidget);
    await tekan(tester, LogicalKeyboardKey.arrowDown); // gulir teks panjang
    await tekan(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('FASILITAS  ·  2 / 4'), findsOneWidget);

    await kembali(tester);
    expect(fokus(tester), startsWith('Spa'), reason: 'fokus kembali ke konten terakhir dibaca');
    await kembali(tester);
    expect(find.text('Kanal TV'), findsOneWidget);
    expect(fokus(tester), startsWith('Fasilitas'));
    await kembali(tester);
    expect(find.text('Kanal TV'), findsOneWidget);
    expect(p.layar, Layar.terpasang);
    await tutup(tester, p);
  });
}
