import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'model.dart';
import 'penyimpanan.dart';

const versiApp = '0.1.0';

enum Layar { memuat, setelan, kode, terpasang, tidakTersedia, galat }

typedef PembuatApi = ApiTv Function(Setelan setelan);

/// Alur TV: setelan → daftar → tunggu dipasang → pantau status.
///
/// Hanya satu permintaan berjalan pada satu waktu; putaran berikutnya dijadwalkan setelah selesai.
class Pengendali extends ChangeNotifier {
  Pengendali({required this.simpanan, required this.model, PembuatApi? buatApi})
    : _buatApi = buatApi ?? ((s) => ApiTv(server: s.server, database: s.database));

  final Penyimpanan simpanan;
  final String model;
  final PembuatApi _buatApi;

  static const jedaMenunggu = Duration(seconds: 5);
  static const jedaTerpasang = Duration(seconds: 60);
  static const jedaTerlaluSering = Duration(minutes: 5);

  Layar layar = Layar.memuat;
  Setelan setelan = Setelan.bawaan;
  StatusTv? status;
  String? kode;
  String? pesan;

  /// Benar bila pernah tersimpan: layar setelan boleh ditutup tanpa menyimpan.
  bool sudahDiatur = false;

  /// Jeda sampai putaran berikutnya (dibaca juga oleh tes).
  Duration? jedaBerikut;

  ApiTv? _api;
  Timer? _jadwal;
  int _generasi = 0; // jawaban dari putaran lama diabaikan
  int _gagalBeruntun = 0;
  bool _dibuang = false;

  Future<void> mulai() async {
    final tersimpan = await simpanan.bacaSetelan();
    if (tersimpan == null) {
      _tampil(Layar.setelan);
      return;
    }
    setelan = tersimpan.rapikan();
    sudahDiatur = true;
    // Tampilkan keadaan terakhir lebih dulu, supaya TV tetap berguna tanpa jaringan
    final terakhir = await simpanan.bacaStatus();
    if (terakhir != null && await simpanan.bacaToken() != null) _terapkan(terakhir);
    _api = _buatApi(setelan);
    await putaran();
  }

  Future<void> simpanSetelan(Setelan baru) async {
    final pindah = baru.server != setelan.server || baru.database != setelan.database;
    _berhenti();
    if (pindah) {
      // Token hanya berlaku di server yang menerbitkannya
      await simpanan.hapusPemasangan();
      status = null;
      kode = null;
    }
    await simpanan.simpanSetelan(baru);
    setelan = baru;
    sudahDiatur = true;
    _api = _buatApi(baru);
    _tampil(Layar.memuat);
    await putaran();
  }

  void bukaSetelan() {
    _berhenti();
    _tampil(Layar.setelan);
  }

  Future<void> tutupSetelan() async {
    if (!sudahDiatur) return;
    _tampil(Layar.memuat);
    await putaran();
  }

  /// Satu kali tanya-jawab dengan server.
  Future<void> putaran() async {
    _jadwal?.cancel();
    final api = _api;
    if (api == null || _dibuang) return;
    final generasi = ++_generasi;
    bool basi() => generasi != _generasi || _dibuang;

    try {
      var token = await simpanan.bacaToken();
      if (token == null) {
        final hasil = await api.daftar(deviceId: await simpanan.deviceId(), model: model, versiApp: versiApp);
        if (basi()) return;
        await simpanan.simpanToken(hasil.token);
        _gagalBeruntun = 0;
        _terapkan(hasil.status);
        _jadwalkan(jedaMenunggu);
        return;
      }
      final baru = await api.status(token, versiApp: versiApp);
      if (basi()) return;
      _gagalBeruntun = 0;
      switch (baru.pasang) {
        case StatusPasang.dilepas:
          await _daftarUlang();
          return;
        case StatusPasang.terpasang:
          await simpanan.simpanStatus(baru);
          _terapkan(baru);
          _jadwalkan(jedaTerpasang);
        case StatusPasang.menunggu:
          _terapkan(baru);
          _jadwalkan(jedaMenunggu);
      }
    } on TokenTidakSah {
      if (!basi()) await _daftarUlang();
    } on TerlaluSering {
      if (!basi()) _gagal('Terlalu banyak pendaftaran dari jaringan ini.', jedaTerlaluSering);
    } on GalatServer catch (e) {
      if (!basi()) _gagal(e.pesan, _mundur());
    } on JaringanPutus {
      if (!basi()) _gagal('Tidak bisa menghubungi server. Periksa jaringan TV.', _mundur());
    }
  }

  Future<void> _daftarUlang() async {
    await simpanan.hapusPemasangan();
    status = null;
    kode = null;
    _tampil(Layar.memuat);
    _jadwalkan(Duration.zero);
  }

  Duration _mundur() => Duration(seconds: min(60, 5 << min(_gagalBeruntun++, 4)));

  void _gagal(String teks, Duration jeda) {
    pesan = teks;
    // TV yang sudah terpasang tetap menampilkan data terakhir
    if (status?.pasang != StatusPasang.terpasang) {
      _tampil(Layar.galat);
    }
    _jadwalkan(jeda);
  }

  void _terapkan(StatusTv baru) {
    status = baru;
    pesan = null;
    if (baru.pasang == StatusPasang.menunggu) {
      kode = baru.kodePasangan;
      _tampil(Layar.kode);
    } else {
      kode = null;
      _tampil(baru.layananAktif ? Layar.terpasang : Layar.tidakTersedia);
    }
  }

  void _jadwalkan(Duration jeda) {
    if (_dibuang) return;
    jedaBerikut = jeda;
    _jadwal?.cancel();
    _jadwal = Timer(jeda, putaran);
  }

  void _berhenti() {
    _generasi++;
    _jadwal?.cancel();
    jedaBerikut = null;
  }

  void _tampil(Layar baru) {
    layar = baru;
    if (!_dibuang) notifyListeners();
  }

  @override
  void dispose() {
    _dibuang = true;
    _berhenti();
    _api?.tutup();
    super.dispose();
  }
}
