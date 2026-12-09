import 'package:flutter/services.dart';

import 'bahasa.dart';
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

  /// Memanggil [aksi] saat tombol Home ditekan (hanya bila Stayloka menjadi layar Home). Null = berhenti.
  void dengarHome(void Function()? aksi) {
    _saluran.setMethodCallHandler(
      aksi == null
          ? null
          : (panggilan) async {
              if (panggilan.method == 'tombolHome') aksi();
            },
    );
  }

  /// Apakah aplikasi boleh membuka dirinya sesudah TV menyala.
  Future<bool> bolehOtomatis() => _panggil('bolehOtomatis');

  /// Membuka layar izin Android. False bila TV tidak menyediakannya.
  Future<bool> mintaOtomatis() => _panggil('mintaOtomatis');

  /// Setelan Android milik TV. Hanya dipanggil dari layar Setelan, yang terkunci PIN.
  Future<bool> bukaSetelanTv() => _panggil('bukaSetelanTv');

  Future<bool> bukaAplikasi(String paket) => _panggil('bukaAplikasi', paket);
  Future<bool> bukaHdmi(int nomor) => _panggil('bukaHdmi', nomor);
  Future<bool> bukaTuner() => _panggil('bukaTuner');

  /// Membuka kanal yang diputar di luar aplikasi ini. Mengembalikan pesan bila tidak bisa.
  Future<String?> buka(Kanal kanal, [Teks teks = Teks.indonesia]) async {
    switch (kanal.sumber) {
      case 'aplikasi':
        return await bukaAplikasi(kanal.nilai) ? null : teks.belumTerpasang(kanal.nama);
      case 'hdmi':
        final nomor = int.tryParse(kanal.nilai);
        return nomor != null && await bukaHdmi(nomor) ? null : teks.hdmiTidakAda(kanal.nilai);
      case 'tuner':
        return await bukaTuner() ? null : teks.siaranTidakAda;
      default:
        return teks.tidakBisaDibuka(kanal.nama);
    }
  }
}
