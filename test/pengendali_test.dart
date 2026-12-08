import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

void main() {
  late ServerTiruan server;
  late SimpananMemori simpanan;
  late Pengendali p;

  setUp(() {
    server = ServerTiruan();
    simpanan = SimpananMemori()..setelan = Setelan.bawaan;
    p = server.pengendali(simpanan);
  });
  tearDown(() => p.dispose());

  Future<http.Response> daftarBerhasil(http.Request r) async => r.url.path.endsWith('/daftar')
      ? ServerTiruan.baik({'token': 'tok-1', 'kode_pasangan': 'K7M2QX'})
      : ServerTiruan.baik(ServerTiruan.menunggu);

  void sudahTerpasang() {
    simpanan.token = 'tok-1';
    server.jawab = (r) async => ServerTiruan.baik(ServerTiruan.terpasang());
  }

  test('pertama kali: layar setelan, belum menghubungi server', () async {
    simpanan.setelan = null;
    await p.mulai();
    expect(p.layar, Layar.setelan);
    expect(p.sudahDiatur, isFalse);
    expect(server.permintaan, isEmpty);
  });

  test('daftar, tampilkan kode, lalu terpasang', () async {
    server.jawab = daftarBerhasil;
    await p.mulai();
    expect(p.layar, Layar.kode);
    expect(p.kode, 'K7M2QX');
    expect(simpanan.token, 'tok-1');
    expect(p.jedaBerikut, Pengendali.jedaMenunggu);

    final daftar = server.permintaan.single;
    expect(daftar.url.toString(), 'https://stayloka.selstudio.id/stayloka/api/tv/daftar');
    expect(daftar.headers.containsKey('X-Odoo-Database'), isFalse, reason: 'server internet: dari domain');
    expect(daftar.headers.containsKey('Authorization'), isFalse);
    expect(jsonDecode(daftar.body), {'device_id': 'perangkat-uji', 'model': 'TV Uji', 'versi_app': versiApp});

    server.jawab = (r) async => ServerTiruan.baik(ServerTiruan.terpasang());
    await p.putaran();
    expect(server.permintaan.last.headers['Authorization'], 'Bearer tok-1');
    expect(p.layar, Layar.terpasang);
    expect(p.status!.nomorKamar, '101');
    expect(p.jedaBerikut, Pengendali.jedaTerpasang);
    expect(simpanan.status, isNotNull);
  });

  test('layanan ditangguhkan: layar tidak tersedia', () async {
    sudahTerpasang();
    await p.mulai();
    server.jawab = (r) async => ServerTiruan.baik(ServerTiruan.terpasang('ditangguhkan'));
    await p.putaran();
    expect(p.layar, Layar.tidakTersedia);
  });

  for (final (nama, jawaban) in [
    ('TV dilepas', ServerTiruan.baik({'status_pasang': 'dilepas'})),
    ('token ditolak', ServerTiruan.gagal(401, 'Token TV tidak dikenal.')),
  ]) {
    test('$nama: data dihapus lalu daftar ulang', () async {
      sudahTerpasang();
      await p.mulai();
      server.jawab = (r) async => jawaban;
      await p.putaran();
      expect(simpanan.token, isNull);
      expect(simpanan.status, isNull);
      expect(p.status, isNull);
      expect(p.jedaBerikut, Duration.zero);
      server.jawab = daftarBerhasil;
      await p.putaran();
      expect(p.layar, Layar.kode);
    });
  }

  test('jaringan putus saat terpasang: data terakhir tetap tampil, token tidak dibuang', () async {
    sudahTerpasang();
    await p.mulai();
    server.jawab = (r) async => throw http.ClientException('putus');
    await p.putaran();
    expect(p.layar, Layar.terpasang);
    expect(simpanan.token, 'tok-1');
  });

  test('menyala tanpa jaringan: memakai status tersimpan', () async {
    simpanan
      ..token = 'tok-1'
      ..status = StatusTv.dariJson(ServerTiruan.terpasang());
    server.jawab = (r) async => throw http.ClientException('putus');
    await p.mulai();
    expect(p.layar, Layar.terpasang);
    expect(p.status!.namaProperti, 'Hotel Uji Stayloka');
  });

  test('galat sebelum terpasang: jeda bertambah sampai 60 detik', () async {
    server.jawab = (r) async => http.Response('<html>Not Found</html>', 404);
    await p.mulai();
    expect(p.layar, Layar.galat);
    expect(p.pesan, 'Server atau database tidak ditemukan.');
    final jeda = [p.jedaBerikut!.inSeconds];
    for (var i = 0; i < 5; i++) {
      await p.putaran();
      jeda.add(p.jedaBerikut!.inSeconds);
    }
    expect(jeda, [5, 10, 20, 40, 60, 60]);
  });

  test('terlalu sering mendaftar: tunggu 5 menit', () async {
    server.jawab = (r) async => ServerTiruan.gagal(429, 'x');
    await p.mulai();
    expect(p.jedaBerikut, Pengendali.jedaTerlaluSering);
  });

  test('ganti server membuang token; simpan ulang server yang sama tidak', () async {
    sudahTerpasang();
    await p.mulai();
    await p.simpanSetelan(Setelan.bawaan);
    expect(simpanan.token, 'tok-1');
    server.jawab = daftarBerhasil;
    server.permintaan.clear();
    await p.simpanSetelan(const Setelan('http://192.168.1.10:8069', 'stayloka'));
    expect(server.permintaan.single.url.path, endsWith('/daftar'));
    expect(server.permintaan.single.headers['X-Odoo-Database'], 'stayloka', reason: 'server lokal');
    expect(p.layar, Layar.kode);
  });

  test('setelan lama yang menyimpan database tidak melepas TV', () async {
    simpanan.setelan = const Setelan('https://stayloka.selstudio.id', 'stayloka');
    sudahTerpasang();
    await p.mulai();
    expect(p.setelan.database, '');
    expect(server.permintaan.every((r) => !r.headers.containsKey('X-Odoo-Database')), isTrue);
    // Membuka setelan lalu menyimpan tanpa mengubah apa pun
    await p.simpanSetelan(Setelan.periksa(p.setelan.server, 'stayloka').setelan!);
    expect(simpanan.token, 'tok-1');
    expect(p.layar, Layar.terpasang);
  });

  test('pemeriksaan alamat server', () {
    final internet = Setelan.periksa('stayloka.selstudio.id/', ' stayloka ').setelan!;
    expect(internet.server, 'https://stayloka.selstudio.id');
    expect(internet.database, '');
    expect(Setelan.periksa('https://a.b', '').setelan, isNotNull);
    expect(Setelan.periksa('http://192.168.1.10:8069', ' x ').setelan!.database, 'x');
    expect(Setelan.periksa('http://192.168.1.10:8069', '  ').setelan, isNull);
    expect(Setelan.periksa('http://172.16.0.5', 'x').setelan, isNotNull);
    expect(Setelan.periksa('http://stayloka.selstudio.id', 'x').setelan, isNull);
    expect(Setelan.periksa('http://172.32.0.1', 'x').setelan, isNull);
    expect(Setelan.periksa('', 'x').setelan, isNull);
    expect(Setelan.periksa('ftp://a.b', 'x').setelan, isNull);
  });
}
