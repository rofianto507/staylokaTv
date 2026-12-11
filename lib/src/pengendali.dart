import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'gudang.dart';
import 'konfigurasi.dart';
import 'model.dart';
import 'penyimpanan.dart';

const versiApp = '0.12.0';

enum Layar { memuat, pin, setelan, kode, terpasang, tidakTersedia, galat }

typedef PembuatApi = ApiTv Function(Setelan setelan);

/// Sambutan yang sedang tampil. Hanya ada di memori: nama tamu tidak ditulis ke penyimpanan TV.
class Sambutan {
  const Sambutan(this.namaTamu, this.inapId);
  final String namaTamu;
  final Object? inapId;
}

/// Pesan dari resepsionis yang menunggu dibaca. Hanya di memori, seperti sambutan.
class PesanTamu {
  const PesanTamu(this.id, this.teks);
  final int id;
  final String teks;
}

bool _selaluAktif() => true;

/// Alur TV: setelan → daftar → tunggu dipasang → detak, ambil konfigurasi, jalankan perintah.
///
/// Hanya satu permintaan berjalan pada satu waktu; putaran berikutnya dijadwalkan setelah selesai.
class Pengendali extends ChangeNotifier {
  Pengendali({
    required this.simpanan,
    required this.gudang,
    required this.model,
    PembuatApi? buatApi,
    this.layarAktif = _selaluAktif,
  }) : _buatApi = buatApi ?? ((s) => ApiTv(server: s.server, database: s.database));

  final Penyimpanan simpanan;
  final Gudang gudang;
  final String model;
  final PembuatApi _buatApi;

  /// False saat TV siaga: sambutan ditunda sampai ada yang bisa melihatnya.
  final bool Function() layarAktif;

  static const jedaMenunggu = Duration(seconds: 5);
  static const jedaTerpasang = Duration(seconds: 60);
  static const jedaKontenGagal = Duration(seconds: 15);
  static const jedaTerlaluSering = Duration(minutes: 5);
  static const pinSalahMaks = 5;
  static const lamaTerkunci = Duration(minutes: 1);

  /// Selama server tidak terjangkau, cuaca terakhir hanya dipakai selama ini.
  static const umurCuacaMaks = Duration(hours: 3);

  Layar layar = Layar.memuat;
  Setelan setelan = Setelan.bawaan;
  StatusTv? status;
  String? kode;
  String? pesan;

  /// Konfigurasi terbit yang sedang dipakai; null = belum ada, tampilkan layar bawaan.
  Konfigurasi? konfigurasi;
  int versiKonten = 0;

  Sambutan? sambutan;

  /// Pesan resepsionis yang belum ditutup tamu; yang pertama tampil.
  final List<PesanTamu> pesanTamu = [];

  /// Status permintaan layanan per id layanan; null = kamar kosong atau belum diketahui. Hanya di memori.
  Map<int, String>? permintaan;
  int _versiMinta = 0; // detak yang berangkat sebelum permintaan terkirim tidak boleh menimpanya

  String? _bahasaTamu; // dipilih resepsionis saat check-in; null = kamar kosong
  String? _bahasaPilihan; // diganti tamu lewat tombol di TV

  /// [konfigurasi] dalam bahasa yang sedang dipakai di layar.
  Konfigurasi? get konfigurasiTamu => konfigurasi?.berbahasa(_bahasaPilihan ?? _bahasaTamu);

  /// Cuaca dari detak terakhir; null = tidak ditampilkan. Hanya di memori.
  Cuaca? cuaca;
  final _umurCuaca = Stopwatch();

  bool videoAktif = true;

  /// Terlalu banyak PIN salah.
  bool pinTerkunci = false;
  int _pinSalah = 0;
  Timer? _kunciPin;

  /// Naik setiap kali layar tamu harus kembali ke Beranda.
  int sesi = 0;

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
    videoAktif = await simpanan.bacaVideoAktif();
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

  void tutupSambutan() {
    if (sambutan == null) return;
    sambutan = null;
    _tampil(layar);
  }

  void tutupPesan() {
    if (pesanTamu.isEmpty) return;
    pesanTamu.removeAt(0);
    _tampil(layar);
  }

  /// Tombol ID/EN. Berlaku sampai tamu check-out atau resepsionis mengganti bahasanya.
  void gantiBahasa() {
    final k = konfigurasiTamu;
    if (k == null) return;
    _bahasaPilihan = k.teks.inggris ? 'id' : 'en';
    _tampil(layar);
  }

  /// Kirim permintaan layanan sekarang juga. False = tidak sampai; tamu diminta menghubungi resepsionis,
  /// jadi tidak diantre untuk dikirim belakangan.
  Future<bool> mintaLayanan(int layananId) async {
    final api = _api;
    final token = await simpanan.bacaToken();
    if (api == null || token == null) return false;
    final tamu = sesi;
    try {
      final status = await api.minta(token, layananId);
      // Tamu bisa sudah check-out selagi menunggu jawaban
      if (_dibuang || tamu != sesi) return true;
      _versiMinta++;
      permintaan = {...?permintaan, layananId: status};
      _tampil(layar);
      return true;
    } on Exception {
      return false;
    }
  }

  /// TV dinyalakan lagi dari siaga: jangan tunggu putaran berikutnya.
  Future<void> bangun() async {
    if (layar == Layar.setelan || status?.pasang != StatusPasang.terpasang) return;
    await putaran();
  }

  /// TV yang sudah dipasang meminta PIN dulu, supaya tamu tidak bisa mengganti server.
  void bukaSetelan() {
    sambutan = null;
    if (status?.pasang == StatusPasang.terpasang && status?.pinSetelan != null) {
      _tampil(Layar.pin); // putaran tetap berjalan
      return;
    }
    _masukSetelan();
  }

  bool periksaPin(String pin) {
    if (pinTerkunci) return false;
    if (pin == status?.pinSetelan) {
      _pinSalah = 0;
      _masukSetelan();
      return true;
    }
    if (++_pinSalah >= pinSalahMaks) {
      _pinSalah = 0;
      pinTerkunci = true;
      _kunciPin = Timer(lamaTerkunci, () {
        pinTerkunci = false;
        _tampil(layar);
      });
      _tampil(layar);
    }
    return false;
  }

  void tutupPin() {
    final terakhir = status;
    if (layar != Layar.pin || terakhir == null) return;
    layar = Layar.memuat;
    _terapkan(terakhir);
  }

  Future<void> ubahVideo(bool aktif) async {
    videoAktif = aktif;
    _tampil(layar);
    await simpanan.simpanVideoAktif(aktif);
  }

  /// Tombol Home menutup PIN dan Setelan, supaya tidak tertinggal terbuka di kamar tamu.
  void tombolHome() {
    if (layar == Layar.pin) {
      tutupPin();
    } else if (layar == Layar.setelan) {
      unawaited(tutupSetelan());
    }
  }

  void _masukSetelan() {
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
      // Sebelum terpasang cukup /status; sesudahnya /detak, yang juga membawa perintah
      var perintah = const <Perintah>[];
      Map<int, String>? diminta;
      String? bahasa;
      Cuaca? cuacaBaru;
      final versiMinta = _versiMinta;
      StatusTv baru;
      if (status?.pasang == StatusPasang.terpasang) {
        (status: baru, :perintah, permintaan: diminta, bahasaTamu: bahasa, cuaca: cuacaBaru) = await api.detak(
          token,
          versiApp: versiApp,
          versiKonten: versiKonten,
        );
      } else {
        baru = await api.status(token, versiApp: versiApp);
        // Baru saja dipasang: kamar mungkin sudah terisi, ambil perintahnya sekarang
        if (!basi() && baru.pasang == StatusPasang.terpasang) {
          (status: baru, :perintah, permintaan: diminta, bahasaTamu: bahasa, cuaca: cuacaBaru) = await api.detak(
            token,
            versiApp: versiApp,
            versiKonten: versiKonten,
          );
        }
      }
      if (basi()) return;
      _gagalBeruntun = 0;
      switch (baru.pasang) {
        case StatusPasang.dilepas:
          await _daftarUlang();
          return;
        case StatusPasang.terpasang:
          await simpanan.simpanStatus(baru);
          if (versiMinta == _versiMinta) permintaan = diminta;
          cuaca = cuacaBaru;
          _umurCuaca
            ..reset()
            ..start();
          if (bahasa != _bahasaTamu) {
            _bahasaTamu = bahasa;
            _bahasaPilihan = null;
          }
          _terapkan(baru);
          final riwayat = await simpanan.bacaPerintah();
          final muatUlang = perintah.any((c) => c.jenis == 'muat_ulang' && !riwayat.containsKey(c.id));
          final lengkap = await _sinkronKonten(api, token, baru, basi, paksa: muatUlang);
          if (basi()) return;
          final beres = await _jalankan(api, token, baru, perintah, riwayat, lengkap, basi);
          if (!basi()) _jadwalkan(lengkap && beres ? jedaTerpasang : jedaKontenGagal);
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
  Future<bool> _sinkronKonten(ApiTv api, String token, StatusTv s, bool Function() basi, {bool paksa = false}) async {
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
      if (baru == null || paksa || versi != s.versiTerbit) {
        final data = await api.konfigurasi(token, versi: baru == null || paksa ? null : versi);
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
        await gudang.buangMediaSelain({...baru.media, ?baru.videoLatar});
      }
      if (mentah != null || bertambah) _tampil(layar);

      // Video diunduh sesudah konten tampil; selama itu gambar latar yang dipakai
      final video = baru.videoLatar;
      if (video != null && videoAktif && !await gudang.berkas(video).exists()) {
        try {
          final isi = await api.media(token, video, batas: const Duration(minutes: 5));
          if (basi()) return true;
          if (await gudang.simpanMedia(video, isi)) {
            _tampil(layar);
          } else {
            lengkap = false;
          }
        } on GalatServer {
          lengkap = false;
        }
      }
      return lengkap;
    } on TokenTidakSah {
      rethrow;
    } on Exception {
      // Jaringan putus, jawaban server tidak dikenal (termasuk skema baru), atau penyimpanan penuh
      return false;
    }
  }

  /// Jalankan perintah berurutan lalu laporkan. Mengembalikan false bila ada yang perlu dicoba lagi.
  /// Perintah yang belum dilaporkan dikirim ulang server di detak berikutnya.
  Future<bool> _jalankan(
    ApiTv api,
    String token,
    StatusTv s,
    List<Perintah> perintah,
    Map<int, HasilPerintah> riwayat,
    bool kontenSegar,
    bool Function() basi,
  ) async {
    var beres = true;
    for (final c in perintah) {
      if (basi()) return beres;
      var hasil = riwayat[c.id];
      if (hasil == null) {
        hasil = _eksekusi(c, s, kontenSegar);
        if (hasil == null) continue; // ditunda
        riwayat[c.id] = hasil;
        await simpanan.simpanPerintah(riwayat);
      }
      try {
        await api.laporPerintah(token, c.id, hasil);
      } on JaringanPutus {
        beres = false;
      } on GalatServer {
        beres = false;
      }
    }
    return beres;
  }

  /// Null = belum bisa dijalankan sekarang.
  HasilPerintah? _eksekusi(Perintah c, StatusTv s, bool kontenSegar) {
    switch (c.jenis) {
      case 'sambut':
        final nama = c.isi['nama_tamu'];
        if (nama is! String || nama.trim().isEmpty) return const HasilPerintah(false, 'Nama tamu kosong.');
        if (!s.layananAktif || !layarAktif()) return null;
        sambutan = Sambutan(nama.trim(), c.isi['inap_id']);
        _bahasaPilihan = null;
        _tampil(layar);
        return const HasilPerintah(true);

      case 'pesan':
        final teks = c.isi['teks'];
        if (teks is! String || teks.trim().isEmpty) return const HasilPerintah(false, 'Isi pesan kosong.');
        if (!s.layananAktif || !layarAktif()) return null;
        pesanTamu.add(PesanTamu(c.id, teks.trim()));
        _tampil(layar);
        return const HasilPerintah(true);

      case 'hapus_tamu':
        if (sambutan?.inapId == c.isi['inap_id']) sambutan = null;
        // Pesan untuk tamu yang sudah check-out tidak boleh terbaca tamu berikutnya
        pesanTamu.clear();
        _bahasaPilihan = null;
        sesi++;
        _tampil(layar);
        // Daftar kanal belum diketahui: belum bisa memastikan ada tidaknya aplikasi lain
        if (s.layananAktif && konfigurasi == null && s.versiTerbit > 0) return null;
        // Aplikasi biasa tidak diizinkan Android menghapus data aplikasi lain; jangan mengaku sudah
        final aplikasi =
            konfigurasi?.kanal.where((k) => k.sumber == 'aplikasi' && k.simpanAkun).map((k) => k.nama).join(', ') ?? '';
        if (aplikasi.isEmpty) return const HasilPerintah(true);
        final pesan = 'Akun di aplikasi $aplikasi tidak bisa dihapus otomatis. Keluar akun lewat TV.';
        return HasilPerintah(false, pesan.length > 500 ? pesan.substring(0, 500) : pesan);

      case 'muat_ulang':
        if (!s.layananAktif || !kontenSegar) return null;
        sesi++;
        _tampil(layar);
        return const HasilPerintah(true);

      default:
        return const HasilPerintah(false, 'Perintah tidak dikenal aplikasi ini.');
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
    sambutan = null;
    pesanTamu.clear();
    permintaan = null;
    _bahasaTamu = null;
    _bahasaPilihan = null;
    cuaca = null;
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
    if (cuaca != null && _umurCuaca.elapsed > umurCuacaMaks) {
      cuaca = null;
      _tampil(layar);
    }
    // TV yang sudah terpasang tetap menampilkan data terakhir
    if (status?.pasang != StatusPasang.terpasang) {
      _tampil(Layar.galat);
    }
    _jadwalkan(jeda);
  }

  void _terapkan(StatusTv baru) {
    status = baru;
    pesan = null;
    // Layar PIN tidak ditimpa putaran berikutnya
    if (layar == Layar.pin && baru.pasang == StatusPasang.terpasang) {
      _tampil(Layar.pin);
      return;
    }
    if (baru.pasang == StatusPasang.menunggu) {
      kode = baru.kodePasangan;
      _tampil(Layar.kode);
    } else {
      kode = null;
      if (!baru.layananAktif) {
        sambutan = null;
        pesanTamu.clear();
      }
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
    _kunciPin?.cancel();
    _berhenti();
    _api?.tutup();
    super.dispose();
  }
}
