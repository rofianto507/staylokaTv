import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/layar_tamu.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

const sambut = {
  'id': 41,
  'jenis': 'sambut',
  'isi': {'inap_id': 17, 'nama_tamu': 'Budi Santoso', 'kamar': '101'},
};
const hapus = {
  'id': 42,
  'jenis': 'hapus_tamu',
  'isi': {'inap_id': 17},
};
const muatUlang = {'id': 43, 'jenis': 'muat_ulang', 'isi': <String, dynamic>{}};

/// Server tiruan yang menyimpan antrean perintah sampai dilaporkan.
class ServerPerintah {
  ServerPerintah({this.aplikasi = false, this.layanan = 'aktif'}) {
    tiruan.jawab = jawab;
  }

  final tiruan = ServerTiruan();
  final bool aplikasi;
  String layanan;
  List<Map<String, dynamic>> antre = [];
  final laporan = <(int, Map<String, dynamic>)>[];
  bool laporanPutus = false;

  Future<http.Response> jawab(http.Request r) async {
    final jalur = r.url.path;
    if (jalur.endsWith('/selesai')) {
      if (laporanPutus) throw http.ClientException('putus');
      final id = int.parse(jalur.split('/').reversed.elementAt(1));
      laporan.add((id, jsonDecode(r.body) as Map<String, dynamic>));
      antre.removeWhere((c) => c['id'] == id);
      return ServerTiruan.baik({'id': id, 'status': 'selesai'});
    }
    if (jalur.endsWith('/konfigurasi')) {
      final k = ServerTiruan.contohKonfigurasi();
      (k['branding'] as Map)['gambar_latar'] = null;
      (k['branding'] as Map)['salam_sambutan'] = 'Selamat datang, {nama_tamu}';
      if (aplikasi) {
        (k['kanal'] as List).add({'id': 99, 'nomor': 99, 'nama': 'YouTube', 'sumber': 'aplikasi', 'nilai': 'x'});
      }
      return ServerTiruan.baik({'versi': 1, 'berubah': true, 'konfigurasi': k});
    }
    final status = ServerTiruan.terpasang(layanan, 1);
    return ServerTiruan.baik(jalur.endsWith('/detak') ? {...status, 'perintah': antre} : status);
  }
}

void main() {
  late SimpananMemori simpanan;
  Pengendali? p;

  setUp(() {
    simpanan = SimpananMemori()
      ..setelan = Setelan.bawaan
      ..token = 'tok-1';
  });
  tearDown(() {
    p?.dispose();
    p = null;
  });

  Future<Pengendali> nyala(ServerPerintah s) async {
    p = s.tiruan.pengendali(simpanan);
    await p!.mulai();
    return p!;
  }

  test('baru dipasang: /status lalu langsung /detak; berikutnya hanya /detak', () async {
    final s = ServerPerintah();
    await nyala(s);
    List<String> jalur() => [
      for (final r in s.tiruan.permintaan)
        if (r.url.path.endsWith('/status') || r.url.path.endsWith('/detak')) r.url.pathSegments.last,
    ];
    expect(jalur(), ['status', 'detak']);
    s.tiruan.permintaan.clear();
    await p!.putaran();
    expect(jalur(), ['detak']);
    final badan = jsonDecode(s.tiruan.permintaan.first.body) as Map;
    expect(badan, {'versi_app': versiApp, 'versi_konten': 1});
  });

  test('sambut: tampil, dilaporkan, nama tidak ditulis ke penyimpanan', () async {
    final s = ServerPerintah()..antre = [sambut];
    await nyala(s);
    expect(p!.sambutan!.namaTamu, 'Budi Santoso');
    expect(s.laporan.single.$1, 41);
    expect(s.laporan.single.$2, {'berhasil': true});
    expect(jsonEncode(simpanan.status!.keJson()), isNot(contains('Budi')));
    expect(simpanan.perintah[41]!.pesan, isNull);
    expect((await s.tiruan.gudang.bacaKonfigurasi()), isNotNull);
    expect(s.tiruan.gudang.folder.listSync(recursive: true).map((f) => f.path).join(), isNot(contains('Budi')));
  });

  test('laporan tidak sampai: dikirim ulang, perintah tidak dijalankan dua kali', () async {
    final s = ServerPerintah()
      ..antre = [sambut]
      ..laporanPutus = true;
    await nyala(s);
    expect(p!.jedaBerikut, Pengendali.jedaKontenGagal);
    p!.tutupSambutan();
    s.laporanPutus = false;
    await p!.putaran();
    expect(p!.sambutan, isNull, reason: 'sambutan tidak muncul lagi');
    expect(s.laporan.single.$1, 41);
  });

  test('TV siaga: sambutan ditunda sampai layar aktif', () async {
    final s = ServerPerintah()..antre = [sambut];
    var aktif = false;
    p = s.tiruan.pengendali(simpanan, layarAktif: () => aktif);
    await p!.mulai();
    expect(p!.sambutan, isNull);
    expect(s.laporan, isEmpty);
    aktif = true;
    await p!.bangun();
    expect(p!.sambutan, isNotNull);
    expect(s.laporan.single.$1, 41);
  });

  test('hapus_tamu: sambutan hilang, kembali ke Beranda, berhasil', () async {
    final s = ServerPerintah()..antre = [sambut];
    await nyala(s);
    final sesi = p!.sesi;
    s.antre = [hapus];
    await p!.putaran();
    expect(p!.sambutan, isNull);
    expect(p!.sesi, greaterThan(sesi));
    expect(s.laporan.last.$2, {'berhasil': true});
  });

  test('hapus_tamu dengan kanal aplikasi: dilaporkan gagal beserta nama aplikasinya', () async {
    final s = ServerPerintah(aplikasi: true)..antre = [hapus];
    await nyala(s);
    expect(s.laporan.single.$2['berhasil'], isFalse);
    expect(s.laporan.single.$2['pesan'], contains('YouTube'));
  });

  test('hapus_tamu tetap dijalankan saat layanan ditangguhkan; sambut ditunda', () async {
    final s = ServerPerintah(layanan: 'ditangguhkan')
      ..antre = [
        hapus,
        {...sambut, 'id': 44},
      ];
    await nyala(s);
    expect(p!.layar, Layar.tidakTersedia);
    expect(s.laporan.map((l) => l.$1), [42]);
    expect(p!.sambutan, isNull);
  });

  test('muat_ulang mengambil ulang konfigurasi tanpa versi', () async {
    final s = ServerPerintah();
    await nyala(s);
    s.tiruan.permintaan.clear();
    s.antre = [muatUlang];
    await p!.putaran();
    final ambil = s.tiruan.permintaan.singleWhere((r) => r.url.path.endsWith('/konfigurasi'));
    expect(ambil.url.queryParameters, isEmpty);
    expect(s.laporan.single.$1, 43);
  });

  for (final ukuran in const [Size(960, 540), Size(1920, 1080), Size(1280, 800)]) {
    testWidgets('layar sambutan ${ukuran.width.toInt()}x${ukuran.height.toInt()}: OK ke Beranda', (tester) async {
      tester.view.physicalSize = ukuran;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      const panjang = 'Raden Mas Bambang Prakoso Wiryodiningrat Kusumaatmaja beserta keluarga';
      final s = ServerPerintah()
        ..antre = [
          {
            ...sambut,
            'isi': {'inap_id': 17, 'nama_tamu': panjang},
          },
        ];
      final pengendali = s.tiruan.pengendali(simpanan);
      await tester.pumpWidget(AplikasiStayloka(pengendali: pengendali));
      await tester.runAsync(pengendali.mulai);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Selamat datang,\n$panjang'), findsOneWidget);
      expect(find.text('KAMAR 101'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(LayarSambutan), findsOneWidget, reason: 'Kembali diabaikan');
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await tester.pumpAndSettle();
      expect(find.byType(LayarSambutan), findsNothing);
      expect(find.text('Kanal TV'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      pengendali.dispose();
    });
  }

  testWidgets('layar sambutan pindah sendiri setelah 15 detik', (tester) async {
    final s = ServerPerintah()..antre = [sambut];
    final pengendali = s.tiruan.pengendali(simpanan);
    await tester.pumpWidget(AplikasiStayloka(pengendali: pengendali));
    await tester.runAsync(pengendali.mulai);
    await tester.pump();
    await tester.pump(const Duration(seconds: 14));
    expect(find.byType(LayarSambutan), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(LayarSambutan), findsNothing);
    expect(pengendali.sambutan, isNull);
    await tester.pumpWidget(const SizedBox());
    pengendali.dispose();
  });
}
