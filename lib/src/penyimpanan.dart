import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model.dart';

abstract class Penyimpanan {
  Future<Setelan?> bacaSetelan();
  Future<void> simpanSetelan(Setelan setelan);

  Future<String?> bacaToken();
  Future<void> simpanToken(String token);

  Future<StatusTv?> bacaStatus();
  Future<void> simpanStatus(StatusTv status);

  /// Video latar bisa dimatikan pada TV yang lemah.
  Future<bool> bacaVideoAktif();
  Future<void> simpanVideoAktif(bool aktif);

  /// Perintah yang sudah dijalankan, menurut id.
  Future<Map<int, HasilPerintah>> bacaPerintah();
  Future<void> simpanPerintah(Map<int, HasilPerintah> perintah);

  /// Dipanggil saat TV dilepas, token ditolak, atau server diganti.
  Future<void> hapusPemasangan();

  /// Pengenal acak perangkat, dibuat sekali.
  Future<String> deviceId();
}

/// Token disimpan terenkripsi (Android Keystore), sisanya di preferensi biasa.
class PenyimpananPerangkat implements Penyimpanan {
  final _aman = const FlutterSecureStorage();
  final _pref = SharedPreferencesAsync();

  @override
  Future<Setelan?> bacaSetelan() async {
    final server = await _pref.getString('server');
    final database = await _pref.getString('database');
    return server == null || database == null ? null : Setelan(server, database);
  }

  @override
  Future<void> simpanSetelan(Setelan setelan) async {
    await _pref.setString('server', setelan.server);
    await _pref.setString('database', setelan.database);
  }

  @override
  Future<String?> bacaToken() async {
    try {
      return await _aman.read(key: 'token');
    } on Exception {
      // Kunci enkripsi rusak (mis. sesudah reset pabrik sebagian): daftar ulang
      await _aman.deleteAll();
      return null;
    }
  }

  @override
  Future<void> simpanToken(String token) => _aman.write(key: 'token', value: token);

  @override
  Future<StatusTv?> bacaStatus() async {
    final teks = await _pref.getString('status');
    if (teks == null) return null;
    try {
      return StatusTv.dariJson((jsonDecode(teks) as Map).cast<String, dynamic>());
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> simpanStatus(StatusTv status) => _pref.setString('status', jsonEncode(status.keJson()));

  @override
  Future<void> hapusPemasangan() async {
    await _aman.delete(key: 'token');
    await _pref.remove('status');
    await _pref.remove('perintah');
  }

  @override
  Future<bool> bacaVideoAktif() async => await _pref.getBool('video') ?? true;

  @override
  Future<void> simpanVideoAktif(bool aktif) => _pref.setBool('video', aktif);

  @override
  Future<Map<int, HasilPerintah>> bacaPerintah() async {
    try {
      final j = jsonDecode(await _pref.getString('perintah') ?? '{}') as Map;
      return {
        for (final e in j.entries)
          int.parse(e.key as String): HasilPerintah((e.value as List)[0] as bool, (e.value as List)[1] as String?),
      };
    } on Object {
      return {};
    }
  }

  @override
  Future<void> simpanPerintah(Map<int, HasilPerintah> perintah) {
    // Cukup 100 terakhir: perintah lama sudah ditutup server dan tidak dikirim lagi
    final id = perintah.keys.toList()..sort();
    return _pref.setString(
      'perintah',
      jsonEncode({
        for (final i in id.skip(id.length > 100 ? id.length - 100 : 0))
          '$i': [perintah[i]!.berhasil, perintah[i]!.pesan],
      }),
    );
  }

  @override
  Future<String> deviceId() async {
    var id = await _pref.getString('device_id');
    if (id == null) {
      final acak = Random.secure();
      id = List.generate(16, (_) => acak.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
      await _pref.setString('device_id', id);
    }
    return id;
  }
}
