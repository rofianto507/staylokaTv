/// Klien API TV Stayloka. Kontraknya ada di docs/API_TV.md pada modul Odoo.
library;

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'model.dart';

/// Token tidak dikenal (401): hapus token lalu daftar ulang.
class TokenTidakSah implements Exception {}

/// Terlalu banyak pendaftaran dari jaringan ini (429).
class TerlaluSering implements Exception {}

/// Server menjawab tetapi tidak bisa dipakai. [pesan] boleh ditampilkan.
class GalatServer implements Exception {
  GalatServer(this.pesan);
  final String pesan;
}

/// Server tidak terjangkau.
class JaringanPutus implements Exception {}

class HasilDaftar {
  HasilDaftar(this.token, this.status);
  final String token;
  final StatusTv status;
}

class ApiTv {
  ApiTv({
    required this.server,
    required this.database,
    http.Client? klien,
    this.batasWaktu = const Duration(seconds: 15),
  }) : _klien = klien ?? http.Client();

  final String server;
  final String database;
  final Duration batasWaktu;
  final http.Client _klien;

  Uri _alamat(String jalur, [Map<String, String>? query]) =>
      Uri.parse('$server/stayloka/api/tv/$jalur').replace(queryParameters: query);

  Map<String, String> _kepala([String? token]) => {
    if (database.isNotEmpty) 'X-Odoo-Database': database,
    if (token != null) 'Authorization': 'Bearer $token',
  };

  Future<HasilDaftar> daftar({required String deviceId, required String model, required String versiApp}) async {
    final data = await _kirim(
      () => _klien.post(
        _alamat('daftar'),
        headers: {..._kepala(), 'Content-Type': 'application/json'},
        body: jsonEncode({'device_id': deviceId, 'model': model, 'versi_app': versiApp}),
      ),
    );
    final token = data['token'];
    if (token is! String || token.isEmpty) throw GalatServer('Jawaban server tidak lengkap.');
    return HasilDaftar(token, StatusTv.dariJson({...data, 'status_pasang': 'menunggu'}));
  }

  Future<StatusTv> status(String token, {required String versiApp}) async {
    final data = await _kirim(() => _klien.get(_alamat('status', {'versi_app': versiApp}), headers: _kepala(token)));
    try {
      return StatusTv.dariJson(data);
    } on FormatException {
      throw GalatServer('Jawaban server tidak dikenal.');
    }
  }

  /// Sama dengan [status], ditambah perintah yang belum dilaporkan. Dipakai saat sudah terpasang.
  Future<({StatusTv status, List<Perintah> perintah, Map<int, String>? permintaan, String? bahasaTamu, Cuaca? cuaca})>
  detak(String token, {required String versiApp, required int versiKonten}) async {
    final data = await _kirim(
      () => _klien.post(
        _alamat('detak'),
        headers: {..._kepala(token), 'Content-Type': 'application/json'},
        body: jsonEncode({'versi_app': versiApp, 'versi_konten': versiKonten}),
      ),
    );
    try {
      return (
        status: StatusTv.dariJson(data),
        perintah: Perintah.daftarDari(data['perintah']),
        permintaan: permintaanDari(data['permintaan']),
        bahasaTamu: const ['id', 'en'].contains(data['bahasa_tamu']) ? data['bahasa_tamu'] as String : null,
        cuaca: Cuaca.dari(data['cuaca']),
      );
    } on FormatException {
      throw GalatServer('Jawaban server tidak dikenal.');
    }
  }

  /// Tamu meminta layanan kamar. Mengembalikan status permintaannya.
  Future<String> minta(String token, int layananId) async {
    final data = await _kirim(
      () => _klien.post(
        _alamat('permintaan'),
        headers: {..._kepala(token), 'Content-Type': 'application/json'},
        body: jsonEncode({'layanan_id': layananId}),
      ),
    );
    final status = data['status'];
    if (status is! String) throw GalatServer('Jawaban server tidak lengkap.');
    return status;
  }

  Future<void> laporPerintah(String token, int id, HasilPerintah hasil) => _kirim(
    () => _klien.post(
      _alamat('perintah/$id/selesai'),
      headers: {..._kepala(token), 'Content-Type': 'application/json'},
      body: jsonEncode({'berhasil': hasil.berhasil, 'pesan': ?hasil.pesan}),
    ),
  );

  /// `data` mentah dari /konfigurasi; [versi] adalah versi yang sudah dipegang TV.
  Future<Map<String, dynamic>> konfigurasi(String token, {int? versi}) => _kirim(
    () => _klien.get(_alamat('konfigurasi', versi == null ? null : {'versi': '$versi'}), headers: _kepala(token)),
  );

  /// Isi berkas media. Alamatnya disusun sendiri dari [sha1], supaya token tidak terkirim ke tempat lain.
  Future<List<int>> media(String token, String sha1, {Duration batas = const Duration(seconds: 60)}) async {
    final http.Response jawaban;
    try {
      jawaban = await _klien.get(_alamat('media/$sha1'), headers: _kepala(token)).timeout(batas);
    } on Exception {
      throw JaringanPutus();
    }
    if (jawaban.statusCode == 401) throw TokenTidakSah();
    if (jawaban.statusCode != 200) throw GalatServer('Gambar tidak bisa diambil (kode ${jawaban.statusCode}).');
    return jawaban.bodyBytes;
  }

  Future<Map<String, dynamic>> _kirim(Future<http.Response> Function() minta) async {
    final http.Response jawaban;
    try {
      jawaban = await minta().timeout(batasWaktu);
    } on TimeoutException {
      throw JaringanPutus();
    } on Exception {
      // SocketException, HandshakeException, ClientException: server tidak terjangkau
      throw JaringanPutus();
    }
    if (jawaban.statusCode == 401) throw TokenTidakSah();
    if (jawaban.statusCode == 429) throw TerlaluSering();

    Object? isi;
    try {
      isi = jsonDecode(utf8.decode(jawaban.bodyBytes));
    } on FormatException {
      isi = null; // halaman HTML: alamat atau database salah, atau portal Wi-Fi
    }
    if (jawaban.statusCode == 200 && isi is Map && isi['ok'] == true && isi['data'] is Map) {
      return (isi['data'] as Map).cast<String, dynamic>();
    }
    if (isi is Map && isi['galat'] is String) throw GalatServer(isi['galat'] as String);
    if (jawaban.statusCode == 404) throw GalatServer('Server atau database tidak ditemukan.');
    throw GalatServer('Server bermasalah (kode ${jawaban.statusCode}).');
  }

  void tutup() => _klien.close();
}
