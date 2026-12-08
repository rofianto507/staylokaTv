import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stayloka_tv/src/api.dart';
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
  @override
  Future<void> hapusPemasangan() async {
    token = null;
    status = null;
  }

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
  static Map<String, dynamic> terpasang([String layanan = 'aktif']) => {
    'status_pasang': 'terpasang',
    'properti': {'kode': 'HTL-UJI', 'nama': 'Hotel Uji Stayloka'},
    'kamar': {'nomor': '101'},
    'layanan': layanan,
    'versi_terbit': 1,
  };

  Pengendali pengendali(SimpananMemori simpanan) => Pengendali(
    simpanan: simpanan,
    model: 'TV Uji',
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
