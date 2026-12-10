import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/konfigurasi.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';
import 'package:stayloka_tv/src/sorot.dart';

import 'tiruan.dart';

const _layanan = [
  {'id': 3, 'nama': 'Handuk tambahan', 'nama_en': 'Extra towels', 'ikon': 'handuk'},
  {'id': 4, 'nama': 'Air minum', 'nama_en': null},
];

/// Server tiruan dengan layanan kamar. [permintaan] null = kamar belum check-in.
class _Hotel {
  _Hotel({this.permintaan = const [], this.layanan = _layanan});

  List<Map<String, Object?>>? permintaan;
  final List<Map<String, Object?>> layanan;
  bool gagal = false;
  final diminta = <int>[];
  final server = ServerTiruan();

  Map<String, dynamic> konfigurasi(String bahasa) {
    final k = ServerTiruan.contohKonfigurasi(jumlahKanal: 3);
    (k['branding'] as Map)['gambar_latar'] = null;
    (k['branding'] as Map)['bahasa'] = bahasa;
    if (layanan.isNotEmpty) k['layanan_kamar'] = layanan;
    return k;
  }

  Future<Pengendali> buka(WidgetTester tester, {String bahasa = 'id', Size ukuran = const Size(960, 540)}) async {
    tester.view.physicalSize = ukuran;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server.jawab = (r) async {
      final jalur = r.url.path;
      if (jalur.endsWith('/konfigurasi')) {
        return ServerTiruan.baik({'versi': 1, 'berubah': true, 'konfigurasi': konfigurasi(bahasa)});
      }
      if (jalur.endsWith('/permintaan')) {
        if (gagal) return http.Response('', 502);
        final id = (jsonDecode(r.body) as Map)['layanan_id'] as int;
        diminta.add(id);
        return ServerTiruan.baik({'id': 90, 'layanan_id': id, 'status': 'baru'});
      }
      return ServerTiruan.baik({...ServerTiruan.terpasang('aktif', 1), 'permintaan': permintaan});
    };
    final simpanan = SimpananMemori()
      ..setelan = Setelan.bawaan
      ..token = 'tok';
    final p = server.pengendali(simpanan);
    await tester.pumpWidget(AplikasiStayloka(pengendali: p, jam: () => DateTime.utc(2026, 12, 8, 3, 5)));
    await tester.runAsync(p.mulai);
    await tester.pumpAndSettle();
    return p;
  }
}

Future<void> _tutup(WidgetTester tester, Pengendali p) async {
  await tester.pumpWidget(const SizedBox());
  p.dispose();
  await tester.runAsync(p.gudang.kosongkan);
}

Future<void> _tekan(WidgetTester tester, LogicalKeyboardKey k) async {
  await tester.sendKeyEvent(k);
  await tester.pumpAndSettle();
}

/// Teks di dalam kartu yang sedang difokus.
String _fokus(WidgetTester tester) {
  final sorot = FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<Sorot>();
  if (sorot == null) return '';
  return tester
      .widgetList<Text>(find.descendant(of: find.byWidget(sorot), matching: find.byType(Text)))
      .map((t) => t.data ?? '')
      .join('|');
}

/// Dari kanal pertama: bawah ke informasi hotel, bawah lagi ke tombol Layanan Kamar.
Future<void> _keHalamanLayanan(WidgetTester tester) async {
  await _tekan(tester, LogicalKeyboardKey.arrowDown);
  await _tekan(tester, LogicalKeyboardKey.arrowDown);
  await _tekan(tester, LogicalKeyboardKey.select);
}

void main() {
  test('konfigurasi: daftar layanan, nama Inggris bila ada', () {
    final k = Konfigurasi.dariJson(_Hotel().konfigurasi('en'));
    expect([for (final l in k.layanan) l.tampil(k.teks)], ['Extra towels', 'Air minum']);
    expect(Konfigurasi.dariJson(_Hotel(layanan: const []).konfigurasi('id')).layanan, isEmpty);
  });

  testWidgets('kartu layanan berikon; tanpa ikon dari server memakai lonceng', (tester) async {
    final p = await _Hotel().buka(tester);
    await _keHalamanLayanan(tester);
    expect(find.byIcon(Icons.bathtub), findsOneWidget);
    expect(find.byIcon(Icons.room_service), findsOneWidget);
    await _tutup(tester, p);
  });

  test('status permintaan: null berarti kamar kosong', () {
    expect(permintaanDari(null), isNull);
    expect(permintaanDari([]), isEmpty);
    expect(
      permintaanDari([
        {'id': 1, 'layanan_id': 3, 'status': 'diproses'},
        {'rusak': true},
      ]),
      {3: 'diproses'},
    );
  });

  for (final ukuran in const [Size(960, 540), Size(1280, 720), Size(1920, 1080)]) {
    testWidgets('tombol Layanan Kamar muat dan bisa dicapai di ${ukuran.width.toInt()}', (tester) async {
      final p = await _Hotel().buka(tester, ukuran: ukuran);
      expect(find.text('Layanan Kamar'), findsOneWidget);
      expect(find.textContaining('Uji-Guest  ·  sandi-tamu', findRichText: true), findsOneWidget);
      await _tekan(tester, LogicalKeyboardKey.arrowDown);
      await _tekan(tester, LogicalKeyboardKey.arrowDown);
      expect(_fokus(tester), 'Layanan Kamar');
      expect(tester.takeException(), isNull);
      await _tutup(tester, p);
    });
  }

  testWidgets('tombol tersembunyi saat kamar kosong atau hotel tanpa layanan', (tester) async {
    for (final hotel in [_Hotel(permintaan: null), _Hotel(layanan: const [])]) {
      final p = await hotel.buka(tester);
      expect(find.text('Layanan Kamar'), findsNothing);
      expect(find.text('buka'), findsOneWidget, reason: 'petunjuk tombol tetap ada');
      await _tutup(tester, p);
    }
  });

  testWidgets('minta layanan: OK dua kali, tampil Terkirim, tidak terkirim ganda', (tester) async {
    final hotel = _Hotel();
    final p = await hotel.buka(tester);
    await _keHalamanLayanan(tester);
    expect(_fokus(tester), 'Handuk tambahan');

    await _tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('Tekan OK sekali lagi untuk mengirim'), findsOneWidget);
    expect(hotel.diminta, isEmpty);

    await _tekan(tester, LogicalKeyboardKey.select);
    expect(hotel.diminta, [3]);
    expect(find.text('✓  Terkirim'), findsOneWidget);

    await _tekan(tester, LogicalKeyboardKey.select);
    await _tekan(tester, LogicalKeyboardKey.select);
    expect(hotel.diminta, [3]);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_fokus(tester), 'Layanan Kamar', reason: 'fokus kembali ke tombolnya');
    await _tutup(tester, p);
  });

  testWidgets('pindah kartu membatalkan pilihan', (tester) async {
    final hotel = _Hotel();
    final p = await hotel.buka(tester);
    await _keHalamanLayanan(tester);
    await _tekan(tester, LogicalKeyboardKey.select);
    await _tekan(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('Tekan OK sekali lagi untuk mengirim'), findsNothing);
    await _tekan(tester, LogicalKeyboardKey.arrowLeft);
    await _tekan(tester, LogicalKeyboardKey.select);
    expect(hotel.diminta, isEmpty);
    await _tutup(tester, p);
  });

  testWidgets('gagal terkirim: tamu diminta menghubungi resepsionis', (tester) async {
    final hotel = _Hotel()..gagal = true;
    final p = await hotel.buka(tester);
    await _keHalamanLayanan(tester);
    await _tekan(tester, LogicalKeyboardKey.select);
    await _tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('Permintaan tidak terkirim. Silakan hubungi resepsionis.'), findsOneWidget);
    expect(find.text('✓  Terkirim'), findsNothing);
    await _tutup(tester, p);
  });

  testWidgets('status dari server ikut berubah; check-out menutup halaman', (tester) async {
    final hotel = _Hotel(
      permintaan: [
        {'id': 90, 'layanan_id': 3, 'status': 'diproses'},
      ],
    );
    final p = await hotel.buka(tester, bahasa: 'en');
    await _tekan(tester, LogicalKeyboardKey.arrowDown);
    await _tekan(tester, LogicalKeyboardKey.arrowDown);
    await _tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('Extra towels'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);

    hotel.permintaan = [
      {'id': 90, 'layanan_id': 3, 'status': 'selesai'},
    ];
    await tester.runAsync(p.putaran);
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);

    hotel.permintaan = null;
    await tester.runAsync(p.putaran);
    await tester.pumpAndSettle();
    expect(find.text('Extra towels'), findsNothing);
    expect(find.text('TV Channels'), findsOneWidget);
    expect(find.text('Guest Services'), findsNothing);
    await _tutup(tester, p);
  });
}
