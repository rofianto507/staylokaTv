import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stayloka_tv/src/konfigurasi.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

void main() {
  late ServerTiruan server;
  late SimpananMemori simpanan;
  late Pengendali p;

  setUp(() {
    server = ServerTiruan();
    simpanan = SimpananMemori()
      ..setelan = Setelan.bawaan
      ..token = 'tok-1';
    p = server.pengendali(simpanan);
  });
  tearDown(() async {
    p.dispose();
    await server.gudang.kosongkan();
  });

  int jumlah(String bagian) => server.permintaan.where((r) => r.url.path.contains(bagian)).length;

  test('masa tayang disaring menurut tanggal setempat; kategori kosong disembunyikan', () {
    final k = Konfigurasi.dariJson(ServerTiruan.contohKonfigurasi());
    final tampil = k.kategoriTayang(DateTime.utc(2026, 12, 8, 3));
    expect(tampil.map((x) => x.nama), ['Fasilitas', 'Restoran']);
    expect(tampil.first.konten.map((c) => c.judul), isNot(contains('Sudah Lewat')));
    // 31 Des 2099 pukul 18.00 UTC sudah 1 Jan 2100 di WIB: "Ruang Anak" tidak tayang lagi
    final lewat = k.kategoriTayang(DateTime.utc(2099, 12, 31, 18));
    expect(lewat.first.konten.map((c) => c.judul), isNot(contains('Ruang Anak')));
  });

  test('sidik media yang bukan sha1 ditolak (tidak boleh jadi nama berkas sembarang)', () {
    final mentah = ServerTiruan.contohKonfigurasi();
    (mentah['branding'] as Map)['logo'] = {'sha1': '../../shared_prefs/x'};
    expect(Konfigurasi.dariJson(mentah).logo, isNull);
  });

  test('ambil konfigurasi dan gambar sekali, ambil lagi hanya bila versi berubah', () async {
    server.terbit(1);
    await p.mulai();
    expect(p.konfigurasi!.namaProperti, 'Hotel Uji Stayloka');
    expect(p.versiKonten, 1);
    expect(p.jedaBerikut, Pengendali.jedaTerpasang);
    expect(server.gudang.berkas(ServerTiruan.sidik).existsSync(), isTrue);
    final media = server.permintaan.singleWhere((r) => r.url.path.contains('/media/'));
    expect(media.url.toString(), 'https://stayloka.selstudio.id/stayloka/api/tv/media/${ServerTiruan.sidik}');
    expect(media.headers['Authorization'], 'Bearer tok-1');

    await p.putaran();
    expect(jumlah('/konfigurasi'), 1);
    expect(jumlah('/media/'), 1);

    server.terbit(2);
    await p.putaran();
    expect(p.versiKonten, 2);
    expect(jumlah('/konfigurasi'), 2);
    expect(jumlah('/media/'), 1, reason: 'gambar yang sama tidak diunduh ulang');
  });

  test('gambar rusak tidak disimpan dan dicoba lagi', () async {
    server.terbit(1);
    final asli = server.jawab;
    server.jawab = (r) async => r.url.path.contains('/media/') ? http.Response('rusak', 200) : await asli(r);
    await p.mulai();
    expect(p.konfigurasi, isNotNull, reason: 'konten tetap tampil tanpa gambar');
    expect(server.gudang.berkas(ServerTiruan.sidik).existsSync(), isFalse);
    expect(p.jedaBerikut, Pengendali.jedaKontenGagal);
    server.jawab = asli;
    await p.putaran();
    expect(server.gudang.berkas(ServerTiruan.sidik).existsSync(), isTrue);
  });

  test('menyala tanpa jaringan: konten tersimpan tetap tampil', () async {
    server.terbit(1);
    await p.mulai();
    p.dispose();

    p = server.pengendali(simpanan);
    server.jawab = (r) async => throw http.ClientException('putus');
    await p.mulai();
    expect(p.layar, Layar.terpasang);
    expect(p.konfigurasi!.kanal, hasLength(12));
    expect(p.versiKonten, 1);
  });

  test('membatalkan setelan tanpa jaringan tidak tertahan di layar memuat', () async {
    server.terbit(1);
    await p.mulai();
    server.jawab = (r) async => throw http.ClientException('putus');
    p.bukaSetelan();
    await p.tutupSetelan();
    expect(p.layar, Layar.terpasang);
  });

  test('skema yang belum dikenal: konten lama dipertahankan', () async {
    server.terbit(1);
    await p.mulai();
    server.terbit(2, konfigurasi: {...ServerTiruan.contohKonfigurasi(), 'skema': 9});
    await p.putaran();
    expect(p.versiKonten, 1);
    expect(p.konfigurasi, isNotNull);
  });

  test('konfigurasi properti lain ditolak', () async {
    server.terbit(1, konfigurasi: ServerTiruan.contohKonfigurasi(kode: 'HTL-LAIN'));
    await p.mulai();
    expect(p.konfigurasi, isNull);
  });

  test('TV dilepas: konten dan gambar ikut terhapus', () async {
    server.terbit(1);
    await p.mulai();
    server.jawab = (r) async => ServerTiruan.baik({'status_pasang': 'dilepas'});
    await p.putaran();
    expect(p.konfigurasi, isNull);
    expect(server.gudang.folder.existsSync(), isFalse);
  });
}
