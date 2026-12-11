import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/konfigurasi.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

Map<String, dynamic> _konfigurasi([String bahasa = 'id']) {
  final k = ServerTiruan.contohKonfigurasi(jumlahKanal: 3);
  final b = k['branding'] as Map;
  b['gambar_latar'] = null;
  b['bahasa'] = bahasa;
  b['salam_sambutan'] = 'Halo, {nama_tamu}';
  b['salam_sambutan_en'] = 'Hello, {nama_tamu}';
  final kategori = (k['kategori'] as List).first as Map;
  kategori['nama_en'] = 'Facilities';
  final konten = (k['konten'] as List).first as Map;
  konten['judul_en'] = 'Swimming Pool';
  konten['isi_en'] = 'Open all day';
  return k;
}

/// Server tiruan; [bahasaTamu] null = kamar kosong.
class _Hotel {
  String? bahasaTamu;
  List<Map<String, Object?>> perintah = [];
  final server = ServerTiruan();

  Future<Pengendali> buka(WidgetTester tester, {String bahasa = 'id'}) async {
    tester.view.physicalSize = const Size(960, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server.jawab = (r) async {
      final jalur = r.url.path;
      if (jalur.endsWith('/konfigurasi')) {
        return ServerTiruan.baik({'versi': 1, 'berubah': true, 'konfigurasi': _konfigurasi(bahasa)});
      }
      if (jalur.endsWith('/selesai')) return ServerTiruan.baik({});
      return ServerTiruan.baik({
        ...ServerTiruan.terpasang('aktif', 1),
        'bahasa_tamu': bahasaTamu,
        'perintah': perintah,
      });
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

Future<void> _putaran(WidgetTester tester, Pengendali p) async {
  await tester.runAsync(p.putaran);
  await tester.pumpAndSettle();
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

void main() {
  test('isi Inggris dipakai bila ada; yang kosong memakai teks Indonesia', () {
    final asli = Konfigurasi.dariJson(_konfigurasi());
    final en = asli.berbahasa('en');
    expect(en.teks.inggris, isTrue);
    expect(en.salamSambutan, 'Hello, {nama_tamu}');
    expect([for (final k in en.kategori) k.nama], ['Facilities', 'Restoran', 'Kosong']);
    expect(en.kategori.first.konten[0].judul, 'Swimming Pool');
    expect(en.kategori.first.konten[0].isi, 'Open all day');
    expect(en.kategori.first.konten[1].judul, 'Spa');
    final id = asli.berbahasa(null);
    expect(id.teks.inggris, isFalse);
    expect(id.salamSambutan, 'Halo, {nama_tamu}');
    expect(id.kategori.first.nama, 'Fasilitas');
    // Tanpa pilihan, bahasa bawaan properti yang dipakai
    expect(Konfigurasi.dariJson(_konfigurasi('en')).berbahasa(null).kategori.first.nama, 'Facilities');
  });

  testWidgets('TV mengikuti bahasa tamu, kembali ke bawaan saat kamar kosong', (tester) async {
    final hotel = _Hotel();
    final p = await hotel.buka(tester);
    expect(find.text('Fasilitas'), findsOneWidget);
    hotel.bahasaTamu = 'en';
    await _putaran(tester, p);
    expect(find.text('Facilities'), findsOneWidget);
    expect(find.text('TV Channels'), findsOneWidget);
    hotel.bahasaTamu = null;
    await _putaran(tester, p);
    expect(find.text('Fasilitas'), findsOneWidget);
    await _tutup(tester, p);
  });

  testWidgets('tombol bahasa dicapai dengan remote dan pilihannya bertahan antar detak', (tester) async {
    final hotel = _Hotel()..bahasaTamu = 'id';
    final p = await hotel.buka(tester);
    // Kanal → informasi hotel → baris bawah; tanpa layanan kamar, tombol bahasa yang pertama
    await _tekan(tester, LogicalKeyboardKey.arrowDown);
    await _tekan(tester, LogicalKeyboardKey.arrowDown);
    await _tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('Facilities'), findsOneWidget);
    await _putaran(tester, p);
    expect(find.text('Facilities'), findsOneWidget);
    // Fokus tetap di tombolnya, jadi bisa langsung dikembalikan
    await _tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('Fasilitas'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _tutup(tester, p);
  });

  testWidgets('pilihan tamu hilang saat check-out, walau tamu berikutnya sebahasa', (tester) async {
    final hotel = _Hotel()..bahasaTamu = 'id';
    final p = await hotel.buka(tester);
    p.gantiBahasa();
    await tester.pumpAndSettle();
    expect(find.text('Facilities'), findsOneWidget);
    hotel.perintah = [
      {
        'id': 5,
        'jenis': 'hapus_tamu',
        'isi': {'inap_id': 1},
      },
    ];
    await _putaran(tester, p);
    expect(find.text('Fasilitas'), findsOneWidget);
    await _tutup(tester, p);
  });

  testWidgets('sambutan memakai bahasa tamu', (tester) async {
    final hotel = _Hotel()
      ..bahasaTamu = 'en'
      ..perintah = [
        {
          'id': 7,
          'jenis': 'sambut',
          'isi': {'inap_id': 1, 'nama_tamu': 'John'},
        },
      ];
    final p = await hotel.buka(tester);
    expect(find.text('Hello,\nJohn'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    await _tutup(tester, p);
  });
}
