import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/konfigurasi.dart';
import 'package:stayloka_tv/src/layar_pin.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';
import 'package:stayloka_tv/src/perangkat.dart';
import 'package:stayloka_tv/src/video.dart';
import 'package:stayloka_tv/src/layar_setelan.dart';

import 'tiruan.dart';

class PerangkatIzin extends Perangkat {
  bool boleh = false;
  int diminta = 0;
  int setelanTv = 0;

  @override
  Future<bool> bukaSetelanTv() async {
    setelanTv++;
    return true;
  }

  @override
  Future<bool> bolehOtomatis() async => boleh;
  @override
  Future<bool> mintaOtomatis() async {
    diminta++;
    return false;
  }
}

class PerangkatTiruan extends Perangkat {
  PerangkatTiruan({this.berhasil = true});
  final bool berhasil;
  final dibuka = <String>[];

  @override
  Future<bool> bukaAplikasi(String paket) async => _catat('aplikasi $paket');
  @override
  Future<bool> bukaHdmi(int nomor) async => _catat('hdmi $nomor');
  @override
  Future<bool> bukaTuner() async => _catat('tuner');

  bool _catat(String apa) {
    dibuka.add(apa);
    return berhasil;
  }
}

const kanal = [
  {'nomor': 1, 'nama': 'Berita', 'sumber': 'iptv', 'nilai': 'https://contoh.test/a.m3u8'},
  {'nomor': 2, 'nama': 'YouTube', 'sumber': 'aplikasi', 'nilai': 'com.google.android.youtube.tv'},
  {'nomor': 3, 'nama': 'Konsol', 'sumber': 'hdmi', 'nilai': '2'},
  {'nomor': 4, 'nama': 'TVRI', 'sumber': 'tuner', 'nilai': 'LCN 21'},
  {'nomor': 5, 'nama': 'Olahraga', 'sumber': 'iptv', 'nilai': 'udp://239.1.1.1:1234'},
];

ServerTiruan serverBerpin({String? pin = '246810'}) {
  final server = ServerTiruan();
  final k = ServerTiruan.contohKonfigurasi();
  (k['branding'] as Map)['gambar_latar'] = null;
  k['kanal'] = kanal;
  server.jawab = (r) async {
    if (r.url.path.endsWith('/konfigurasi')) {
      return ServerTiruan.baik({'versi': 1, 'berubah': true, 'konfigurasi': k});
    }
    return ServerTiruan.baik({...ServerTiruan.terpasang('aktif', 1), 'pin_setelan': pin});
  };
  return server;
}

void main() {
  testWidgets('setelan: tombol buka otomatis mengikuti izin Android', (tester) async {
    tester.view.physicalSize = const Size(960, 540);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final tv = PerangkatIzin();
    await tester.pumpWidget(
      MaterialApp(
        home: LayarSetelan(awal: Setelan.bawaan, simpan: (_) {}, ubahVideo: (_) {}, perangkat: tv),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Setelan TV'));
    await tester.pumpAndSettle();
    expect(tv.setelanTv, 1);
    await tester.tap(find.text('Buka otomatis: Mati'));
    await tester.pumpAndSettle();
    expect(tv.diminta, 1);
    expect(find.text('TV ini tidak menyediakan layar izin. Aktifkan lewat komputer.'), findsOneWidget);
    // Teknisi memberi izin, lalu kembali ke aplikasi
    tv.boleh = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Buka otomatis: Nyala'), findsOneWidget);
  });

  late SimpananMemori simpanan;
  setUp(() {
    simpanan = SimpananMemori()
      ..setelan = Setelan.bawaan
      ..token = 'tok';
  });

  test('PIN benar membuka setelan; salah lima kali mengunci', () async {
    final p = serverBerpin().pengendali(simpanan);
    addTearDown(p.dispose);
    await p.mulai();
    p.bukaSetelan();
    expect(p.layar, Layar.pin);
    await p.putaran();
    expect(p.layar, Layar.pin, reason: 'detak tidak menutup layar PIN');
    for (var i = 0; i < 4; i++) {
      expect(p.periksaPin('000000'), isFalse);
    }
    expect(p.pinTerkunci, isFalse);
    expect(p.periksaPin('000000'), isFalse);
    expect(p.pinTerkunci, isTrue);
    expect(p.periksaPin('246810'), isFalse, reason: 'terkunci walau PIN benar');
  });

  test('PIN tetap diminta saat menyala tanpa jaringan', () async {
    final server = serverBerpin();
    var p = server.pengendali(simpanan);
    await p.mulai();
    p.dispose();
    server.jawab = (r) async => throw http.ClientException('putus');
    p = server.pengendali(simpanan);
    addTearDown(p.dispose);
    await p.mulai();
    p.bukaSetelan();
    expect(p.layar, Layar.pin);
    expect(p.periksaPin('246810'), isTrue);
    expect(p.layar, Layar.setelan);
  });

  test('TV belum dipasang, atau server tanpa PIN: setelan langsung terbuka', () async {
    final p = serverBerpin(pin: null).pengendali(simpanan);
    addTearDown(p.dispose);
    await p.mulai();
    p.bukaSetelan();
    expect(p.layar, Layar.setelan);
  });

  test('video latar diunduh sesudah konten tampil; dilewati bila dimatikan', () async {
    final k = ServerTiruan.contohKonfigurasi();
    final b = k['branding'] as Map;
    b['latar_jenis'] = 'video';
    b['latar_video'] = {'sha1': 'a' * 40};
    expect(Konfigurasi.dariJson(k).videoLatar, 'a' * 40);
    expect(Konfigurasi.dariJson(k).media, isNot(contains('a' * 40)));

    simpanan.video = false;
    final server = ServerTiruan()..terbit(1, konfigurasi: k);
    final p = server.pengendali(simpanan);
    addTearDown(p.dispose);
    await p.mulai();
    expect(server.permintaan.where((r) => r.url.path.endsWith('a' * 40)), isEmpty);
    await p.ubahVideo(true);
    await p.putaran();
    expect(server.permintaan.where((r) => r.url.path.endsWith('a' * 40)), hasLength(1));
  });

  test('alamat rtp dibaca sebagai udp', () {
    expect(alamatSiaran('rtp://239.1.1.1:5000').toString(), 'udp://239.1.1.1:5000');
    expect(alamatSiaran('https://a.test/x.m3u8').toString(), 'https://a.test/x.m3u8');
  });

  Future<(Pengendali, PerangkatTiruan)> buka(
    WidgetTester tester, {
    bool berhasil = true,
    Size ukuran = const Size(960, 540),
  }) async {
    tester.view.physicalSize = ukuran;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final perangkat = PerangkatTiruan(berhasil: berhasil);
    final p = serverBerpin().pengendali(simpanan);
    await tester.pumpWidget(AplikasiStayloka(pengendali: p, perangkat: perangkat));
    await tester.runAsync(p.mulai);
    await tester.pumpAndSettle();
    return (p, perangkat);
  }

  Future<void> tutup(WidgetTester tester, Pengendali p) async {
    await tester.pumpWidget(const SizedBox());
    p.dispose();
  }

  // Layar siaran punya pemutar berputar, jadi tidak memakai pumpAndSettle
  Future<void> tekan(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets('OK pada kanal aplikasi, HDMI, tuner membuka fungsi TV', (tester) async {
    final (p, perangkat) = await buka(tester);
    for (var i = 0; i < 3; i++) {
      await tekan(tester, LogicalKeyboardKey.arrowRight);
      await tekan(tester, LogicalKeyboardKey.select);
    }
    expect(perangkat.dibuka, ['aplikasi com.google.android.youtube.tv', 'hdmi 2', 'tuner']);
    await tutup(tester, p);
  });

  testWidgets('kanal yang tidak bisa dibuka memberi tahu, lalu pesannya hilang', (tester) async {
    final (p, _) = await buka(tester, berhasil: false);
    await tekan(tester, LogicalKeyboardKey.arrowRight);
    await tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('YouTube belum terpasang di TV ini.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('YouTube belum terpasang di TV ini.'), findsNothing);
    await tutup(tester, p);
  });

  testWidgets('siaran: layar penuh, pindah kanal IPTV, Kembali ke kanal itu', (tester) async {
    final (p, _) = await buka(tester);
    await tekan(tester, LogicalKeyboardKey.select);
    expect(find.byType(LayarSiaran), findsOneWidget);
    expect(find.text('1   Berita'), findsOneWidget);
    await tekan(tester, LogicalKeyboardKey.arrowUp);
    expect(find.text('5   Olahraga'), findsOneWidget, reason: 'kanal bukan IPTV dilewati');
    // Tanpa pemutar di lingkungan tes: tampil sebagai gagal, bukan macet
    expect(find.text('Siaran tidak bisa diputar.'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LayarSiaran), findsNothing);
    await tekan(tester, LogicalKeyboardKey.select);
    expect(find.text('5   Olahraga'), findsOneWidget, reason: 'fokus kembali ke kanal terakhir');
    await tutup(tester, p);
  });

  for (final ukuran in const [Size(960, 540), Size(1920, 1080), Size(1280, 800)]) {
    testWidgets('PIN dengan remote ${ukuran.width.toInt()}x${ukuran.height.toInt()}', (tester) async {
      final (p, _) = await buka(tester, ukuran: ukuran);
      await tekan(tester, LogicalKeyboardKey.contextMenu);
      expect(find.byType(LayarPin), findsOneWidget);
      // Angka dipilih di layar: fokus awal di "1"
      await tekan(tester, LogicalKeyboardKey.select);
      expect(find.text('●'), findsOneWidget);
      await tekan(tester, LogicalKeyboardKey.arrowDown);
      await tekan(tester, LogicalKeyboardKey.arrowDown);
      await tekan(tester, LogicalKeyboardKey.arrowDown);
      await tekan(tester, LogicalKeyboardKey.select); // Hapus
      expect(find.text('●'), findsNothing);
      // Tombol angka remote
      for (final k in [
        LogicalKeyboardKey.digit2,
        LogicalKeyboardKey.digit4,
        LogicalKeyboardKey.digit6,
        LogicalKeyboardKey.digit8,
        LogicalKeyboardKey.digit1,
        LogicalKeyboardKey.digit0,
      ]) {
        await tekan(tester, k);
      }
      await tekan(tester, LogicalKeyboardKey.arrowRight);
      await tekan(tester, LogicalKeyboardKey.arrowRight);
      await tekan(tester, LogicalKeyboardKey.select); // Masuk
      expect(find.text('Setelan server'), findsOneWidget);
      expect(find.text('Video latar: Nyala'), findsOneWidget);
      await tutup(tester, p);
    });
  }

  testWidgets('tombol Home menutup layar PIN dan Setelan', (tester) async {
    final (p, _) = await buka(tester);
    Future<void> home() async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'stayloka/perangkat',
        const StandardMethodCodec().encodeMethodCall(const MethodCall('tombolHome')),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    await tekan(tester, LogicalKeyboardKey.contextMenu);
    expect(find.byType(LayarPin), findsOneWidget);
    await home();
    expect(p.layar, Layar.terpasang);

    await tekan(tester, LogicalKeyboardKey.contextMenu);
    expect(p.periksaPin('246810'), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Setelan server'), findsOneWidget);
    await home();
    expect(find.text('Setelan server'), findsNothing);
    expect(p.layar, Layar.terpasang);

    // Di luar layar itu tombol Home tidak mengubah apa pun
    await home();
    expect(p.layar, Layar.terpasang);
    await tutup(tester, p);
  });

  testWidgets('layar PIN yang ditinggal kembali sendiri', (tester) async {
    final (p, _) = await buka(tester);
    await tekan(tester, LogicalKeyboardKey.contextMenu);
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(find.byType(LayarPin), findsNothing);
    expect(p.layar, Layar.terpasang);
    await tutup(tester, p);
  });
}
