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
