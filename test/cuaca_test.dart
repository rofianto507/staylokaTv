import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

const _berawan = {
  'suhu': 26,
  'teks': 'Cerah Berawan',
  'teks_en': 'Partly Cloudy',
  'ikon': 'cerah_berawan',
  'malam': false,
};

class _Hotel {
  Map<String, Object?>? cuaca = _berawan;
  List<Map<String, Object?>> perintah = [];
  final server = ServerTiruan();

  Future<Pengendali> buka(
    WidgetTester tester, {
    String bahasa = 'id',
    String? nama,
    Size ukuran = const Size(960, 540),
  }) async {
    tester.view.physicalSize = ukuran;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server.jawab = (r) async {
      final jalur = r.url.path;
      if (jalur.endsWith('/konfigurasi')) {
        final k = ServerTiruan.contohKonfigurasi(jumlahKanal: 3);
        (k['branding'] as Map)['gambar_latar'] = null;
        (k['branding'] as Map)['bahasa'] = bahasa;
        if (nama != null) (k['properti'] as Map)['nama'] = nama;
        return ServerTiruan.baik({'versi': 1, 'berubah': true, 'konfigurasi': k});
      }
      if (jalur.endsWith('/selesai')) return ServerTiruan.baik({});
      return ServerTiruan.baik({...ServerTiruan.terpasang('aktif', 1), 'cuaca': cuaca, 'perintah': perintah});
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

Finder _kaya(String isi) => find.textContaining(isi, findRichText: true);

void main() {
  test('cuaca: isian tidak lengkap dianggap tidak ada', () {
    expect(Cuaca.dari(null), isNull);
    expect(Cuaca.dari({'teks': 'Berawan'}), isNull);
    expect(Cuaca.dari({'suhu': 26, 'teks': ''}), isNull);
    expect(Cuaca.dari(_berawan)!.suhu, 26);
  });

  for (final ukuran in const [Size(960, 540), Size(1280, 720), Size(1920, 1080)]) {
    testWidgets('cuaca muat di pojok kanan atas ${ukuran.width.toInt()}, juga dengan nama hotel panjang', (
      tester,
    ) async {
      final p = await _Hotel().buka(tester, ukuran: ukuran, nama: 'Penginapan Sangat Panjang Sekali ' * 3);
      expect(find.text('26°'), findsOneWidget);
      expect(_kaya('Cerah Berawan  ·  BMKG'), findsOneWidget);
      expect(find.text('Kamar 101'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _tutup(tester, p);
    });
  }

  testWidgets('keterangan mengikuti bahasa', (tester) async {
    final p = await _Hotel().buka(tester, bahasa: 'en');
    expect(_kaya('Partly Cloudy  ·  BMKG'), findsOneWidget);
    await _tutup(tester, p);
  });

  testWidgets('tanpa cuaca hanya jam dan tanggal; muncul dan hilang mengikuti server', (tester) async {
    final hotel = _Hotel()..cuaca = null;
    final p = await hotel.buka(tester);
    expect(_kaya('BMKG'), findsNothing);
    expect(find.text('10.05'), findsOneWidget);
    for (final cuaca in [_berawan, null]) {
      hotel.cuaca = cuaca;
      await tester.runAsync(p.putaran);
      await tester.pumpAndSettle();
      expect(_kaya('BMKG'), cuaca == null ? findsNothing : findsOneWidget);
    }
    await _tutup(tester, p);
  });

  testWidgets('layar sambutan juga menampilkan cuaca', (tester) async {
    final hotel = _Hotel()
      ..perintah = [
        {
          'id': 7,
          'jenis': 'sambut',
          'isi': {'inap_id': 1, 'nama_tamu': 'Budi'},
        },
      ];
    final p = await hotel.buka(tester);
    expect(find.text('Mulai'), findsOneWidget);
    expect(find.text('26°'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _tutup(tester, p);
  });

  testWidgets('semua jenis cuaca punya ikon', (tester) async {
    final hotel = _Hotel();
    final p = await hotel.buka(tester);
    for (final (ikon, malam, gambar) in [
      ('cerah', false, Icons.wb_sunny),
      ('cerah', true, Icons.nightlight_round),
      ('cerah_berawan', true, Icons.nights_stay),
      ('hujan', false, Icons.umbrella),
      ('petir', false, Icons.thunderstorm),
      ('kabut', false, Icons.foggy),
      ('entah', false, Icons.cloud),
    ]) {
      hotel.cuaca = {..._berawan, 'ikon': ikon, 'malam': malam};
      await tester.runAsync(p.putaran);
      await tester.pumpAndSettle();
      expect(find.byIcon(gambar), findsOneWidget, reason: ikon);
    }
    await _tutup(tester, p);
  });
}
