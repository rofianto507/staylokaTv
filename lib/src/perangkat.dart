import 'package:flutter/services.dart';

import 'konfigurasi.dart';

/// Fungsi TV di sisi Android (MainActivity).
class Perangkat {
  const Perangkat();

  static const _saluran = MethodChannel('stayloka/perangkat');

  Future<bool> _panggil(String metode, [Object? isi]) async {
    try {
      return await _saluran.invokeMethod<bool>(metode, isi) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> bukaAplikasi(String paket) => _panggil('bukaAplikasi', paket);
  Future<bool> bukaHdmi(int nomor) => _panggil('bukaHdmi', nomor);
  Future<bool> bukaTuner() => _panggil('bukaTuner');

  /// Membuka kanal yang diputar di luar aplikasi ini. Mengembalikan pesan bila tidak bisa.
  Future<String?> buka(Kanal kanal) async {
    switch (kanal.sumber) {
      case 'aplikasi':
        return await bukaAplikasi(kanal.nilai) ? null : '${kanal.nama} belum terpasang di TV ini.';
      case 'hdmi':
        final nomor = int.tryParse(kanal.nilai);
        return nomor != null && await bukaHdmi(nomor) ? null : 'HDMI ${kanal.nilai} tidak tersedia di TV ini.';
      case 'tuner':
        return await bukaTuner() ? null : 'Siaran TV tidak tersedia di TV ini.';
      default:
        return '${kanal.nama} tidak bisa dibuka di TV ini.';
    }
  }
}
