import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stayloka_tv/src/api.dart';
import 'package:stayloka_tv/src/gudang.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';
import 'package:stayloka_tv/src/penyimpanan.dart';

class SimpananMemori implements Penyimpanan {
  Setelan? setelan;
  String? token;
  StatusTv? status;

  @override
  Future<Setelan?> bacaSetelan() async => setelan;
  @override
  Future<void> simpanSetelan(Setelan s) async => setelan = s;
  @override
  Future<String?> bacaToken() async => token;
  @override
  Future<void> simpanToken(String t) async => token = t;
  @override
  Future<StatusTv?> bacaStatus() async => status;
  @override
  Future<void> simpanStatus(StatusTv s) async => status = s;
  Map<int, HasilPerintah> perintah = {};
  bool video = true;

  @override
  Future<bool> bacaVideoAktif() async => video;
  @override
  Future<void> simpanVideoAktif(bool aktif) async => video = aktif;

  @override
  Future<void> hapusPemasangan() async {
    token = null;
    status = null;
    perintah = {};
  }

  @override
  Future<Map<int, HasilPerintah>> bacaPerintah() async => {...perintah};
  @override
  Future<void> simpanPerintah(Map<int, HasilPerintah> p) async => perintah = {...p};

  @override
  Future<String> deviceId() async => 'perangkat-uji';
}

/// Server tiruan: ubah [jawab] untuk meniru keadaan server.
class ServerTiruan {
  Future<http.Response> Function(http.Request r) jawab = (r) async => baik({});
  final permintaan = <http.Request>[];

  static http.Response baik(Map<String, dynamic> data) =>
      http.Response.bytes(utf8.encode(jsonEncode({'ok': true, 'data': data})), 200);
  static http.Response gagal(int kode, String galat) =>
      http.Response.bytes(utf8.encode(jsonEncode({'ok': false, 'galat': galat})), kode);

  static const menunggu = {'status_pasang': 'menunggu', 'kode_pasangan': 'K7M2QX'};
  static Map<String, dynamic> terpasang([String layanan = 'aktif', int versi = 0]) => {
    'status_pasang': 'terpasang',
    'properti': {'kode': 'HTL-UJI', 'nama': 'Hotel Uji Stayloka'},
    'kamar': {'nomor': '101'},
    'layanan': layanan,
    'versi_terbit': versi,
  };

  static final gambar = utf8.encode('isi-gambar-uji');
  static final sidik = sha1.convert(gambar).toString();

  /// Contoh `konfigurasi` skema 1.
  static Map<String, dynamic> contohKonfigurasi({String kode = 'HTL-UJI', int jumlahKanal = 12}) => {
    'skema': 1,
    'properti': {'kode': kode, 'nama': 'Hotel Uji Stayloka', 'jenis': 'hotel'},
    'branding': {
      'warna_utama': '#0D2330',
      'warna_aksen': '#E8B04B',
      'zona_waktu': 'WIB',
      'alamat': 'Jl. Uji No. 1, Samosir',
      'wifi_nama': 'Uji-Guest',
      'wifi_sandi': 'sandi-tamu',
      'logo': null,
      'gambar_latar': {'sha1': sidik, 'url': '/diabaikan'},
      'latar_jenis': 'gambar',
      'latar_video': null,
    },
    'kamar': [],
    'kanal': [
      for (var i = 1; i <= jumlahKanal; i++)
        {'id': i, 'nomor': i, 'nama': 'Kanal Nomor $i', 'sumber': 'hdmi', 'nilai': '1', 'logo': null},
    ],
    'kategori': [
      {'id': 1, 'nama': 'Fasilitas'},
      {'id': 2, 'nama': 'Restoran'},
      {'id': 3, 'nama': 'Kosong'},
    ],
    'konten': [
      for (final (id, kategori, judul, mulai, selesai) in [
        (11, 1, 'Kolam Renang', null, null),
        (12, 1, 'Spa', null, null),
        (13, 1, 'Gym', null, null),
        (14, 1, 'Ruang Anak', '2026-01-01', '2099-12-31'),
        (15, 1, 'Sudah Lewat', null, '2020-01-01'),
        (21, 2, 'Sarapan Pagi', null, null),
        (31, 3, 'Belum Tayang', '2099-01-01', null),
      ])
        {
          'id': id,
          'kategori_id': kategori,
          'judul': judul,
          'isi': 'Keterangan $judul. ' * 40,
          'gambar': null,
          'tayang_mulai': mulai,
          'tayang_selesai': selesai,
        },
    ],
  };

  /// TV terpasang dengan konten terbit versi [versi].
  void terbit(int versi, {Map<String, dynamic>? konfigurasi}) {
    jawab = (r) async {
      if (r.url.path.endsWith('/konfigurasi')) {
        return baik({'versi': versi, 'berubah': true, 'konfigurasi': konfigurasi ?? contohKonfigurasi()});
      }
      if (r.url.path.contains('/media/')) return http.Response.bytes(gambar, 200);
      return baik(terpasang('aktif', versi));
    };
  }

  late final Gudang gudang = Gudang(Directory.systemTemp.createTempSync('stayloka_uji'));

  Pengendali pengendali(SimpananMemori simpanan, {bool Function()? layarAktif}) => Pengendali(
    simpanan: simpanan,
    gudang: gudang,
    model: 'TV Uji',
    layarAktif: layarAktif ?? () => true,
    buatApi: (s) => ApiTv(
      server: s.server,
      database: s.database,
      klien: MockClient((r) {
        permintaan.add(r);
        return jawab(r);
      }),
    ),
  );
}
