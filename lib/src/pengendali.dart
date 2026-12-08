import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'gudang.dart';
import 'konfigurasi.dart';
import 'model.dart';
import 'penyimpanan.dart';

const versiApp = '0.2.0';

enum Layar { memuat, setelan, kode, terpasang, tidakTersedia, galat }

typedef PembuatApi = ApiTv Function(Setelan setelan);

/// Alur TV: setelan → daftar → tunggu dipasang → pantau status dan ambil konfigurasi.
///
/// Hanya satu permintaan berjalan pada satu waktu; putaran berikutnya dijadwalkan setelah selesai.
class Pengendali extends ChangeNotifier {
  Pengendali({required this.simpanan, required this.gudang, required this.model, PembuatApi? buatApi})
    : _buatApi = buatApi ?? ((s) => ApiTv(server: s.server, database: s.database));

  final Penyimpanan simpanan;
  final Gudang gudang;
  final String model;
  final PembuatApi _buatApi;

  static const jedaMenunggu = Duration(seconds: 5);
  static const jedaTerpasang = Duration(seconds: 60);
  static const jedaKontenGagal = Duration(seconds: 15);
  static const jedaTerlaluSering = Duration(minutes: 5);

  Layar layar = Layar.memuat;
  Setelan setelan = Setelan.bawaan;
  StatusTv? status;
  String? kode;
  String? pesan;

  /// Konfigurasi terbit yang sedang dipakai; null = belum ada, tampilkan layar bawaan.
  Konfigurasi? konfigurasi;
  int versiKonten = 0;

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
    if (terakhir != null && await simpanan.bacaToken() != null) {
      final simpanKonten = await gudang.bacaKonfigurasi();
      if (simpanKonten != null && simpanKonten.konfigurasi.kodeProperti == terakhir.kodeProperti) {
        konfigurasi = simpanKonten.konfigurasi;
        versiKonten = simpanKonten.versi;
      }
      _terapkan(terakhir);
    }
    _api = _buatApi(setelan);
    await putaran();
  }

  Future<void> simpanSetelan(Setelan baru) async {
    final pindah = baru.server != setelan.server || baru.database != setelan.database;
    _berhenti();
    if (pindah) {
      // Token hanya berlaku di server yang menerbitkannya
      await _lupakan();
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
    // Kembali ke layar sebelumnya tanpa menunggu server: tanpa jaringan, layar memuat tidak akan berganti
    final terakhir = status;
    if (terakhir == null) {
      _tampil(Layar.memuat);
    } else {
      _terapkan(terakhir);
    }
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
        await _lupakanKonten(); // pemasangan baru tidak mewarisi isi lama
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
          final lengkap = await _sinkronKonten(api, token, baru, basi);
          if (!basi()) _jadwalkan(lengkap ? jedaTerpasang : jedaKontenGagal);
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

  /// Samakan konten TV dengan versi terbit. Mengembalikan false bila perlu dicoba lagi.
  /// Kegagalan di sini tidak mengganggu layar: konten lama tetap tampil.
  Future<bool> _sinkronKonten(ApiTv api, String token, StatusTv s, bool Function() basi) async {
    if (!s.layananAktif) return true;
    if (konfigurasi != null && (konfigurasi!.kodeProperti != s.kodeProperti || s.versiTerbit == 0)) {
      await _lupakanKonten();
      _tampil(layar);
    }
    if (s.versiTerbit == 0) return true;
    try {
      Map<String, dynamic>? mentah;
      var versi = versiKonten;
      var baru = konfigurasi;
      if (baru == null || versi != s.versiTerbit) {
        final data = await api.konfigurasi(token, versi: baru == null ? null : versi);
        if (basi()) return true;
        final isi = data['konfigurasi'];
        if (isi is Map) {
          mentah = isi.cast<String, dynamic>();
          baru = Konfigurasi.dariJson(mentah);
          versi = data['versi'] as int;
          if (baru.kodeProperti != s.kodeProperti) return false;
        }
      }
      if (baru == null) return false;

      // Gambar diunduh lebih dulu, supaya layar berganti sekaligus
      var lengkap = true;
      var bertambah = false;
      for (final sidik in baru.media) {
        if (await gudang.berkas(sidik).exists()) continue;
        try {
          final isi = await api.media(token, sidik);
          if (basi()) return true;
          if (await gudang.simpanMedia(sidik, isi)) {
            bertambah = true;
          } else {
            lengkap = false;
          }
        } on GalatServer {
          lengkap = false;
        }
      }
      if (basi()) return true;
      if (mentah != null) {
        await gudang.simpanKonfigurasi(versi, mentah);
        konfigurasi = baru;
        versiKonten = versi;
        await gudang.buangMediaSelain(baru.media);
      }
      if (mentah != null || bertambah) _tampil(layar);
      return lengkap;
    } on TokenTidakSah {
      rethrow;
    } on Exception {
      // Jaringan putus, jawaban server tidak dikenal (termasuk skema baru), atau penyimpanan penuh
      return false;
    }
  }

  Future<void> _lupakanKonten() async {
    konfigurasi = null;
    versiKonten = 0;
    await gudang.kosongkan();
  }

  Future<void> _lupakan() async {
    await simpanan.hapusPemasangan();
    status = null;
    kode = null;
    await _lupakanKonten();
  }

  Future<void> _daftarUlang() async {
    await _lupakan();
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
