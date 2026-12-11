/// Isi `konfigurasi` dari /konfigurasi (skema 1, docs/API_TV.md pada modul Odoo).
library;

import 'bahasa.dart';

const skemaDikenal = 1;

String? _teks(Object? v) => v is String && v.trim().isNotEmpty ? v : null;
Iterable<Map> _daftar(Object? v) => v is List ? v.whereType<Map>() : const [];

final _polaSha1 = RegExp(r'^[0-9a-f]{40}$');

/// Sidik berkas media. Dipakai sebagai nama berkas, jadi bentuk lain ditolak.
String? _sha1(Object? media) {
  final v = media is Map ? media['sha1'] : null;
  return v is String && _polaSha1.hasMatch(v) ? v : null;
}

class Kanal {
  const Kanal({
    required this.nomor,
    required this.nama,
    required this.sumber,
    required this.nilai,
    this.logo,
    this.simpanAkun = true,
  });
  final int nomor;
  final String nama;
  final String sumber;
  final String nilai;
  final String? logo;

  /// Aplikasi yang bisa menyimpan akun tamu. Hanya false bila server menyatakannya begitu.
  final bool simpanAkun;
}

class Konten {
  const Konten({
    required this.id,
    required this.judul,
    this.isi,
    this.gambar,
    this.tautan,
    this.mulai,
    this.selesai,
    this.judulInggris,
    this.isiInggris,
  });
  final int id;
  final String judul;
  final String? isi;
  final String? judulInggris;
  final String? isiInggris;
  final String? gambar;

  /// Alamat untuk kode QR di halaman detail.
  final String? tautan;

  /// Tanggal `yyyy-mm-dd` menurut zona waktu properti; null = tanpa batas.
  final String? mulai;
  final String? selesai;

  bool tayang(String hariIni) =>
      (mulai == null || mulai!.compareTo(hariIni) <= 0) && (selesai == null || selesai!.compareTo(hariIni) >= 0);

  Konten get _versiInggris => Konten(
    id: id,
    judul: judulInggris ?? judul,
    isi: isiInggris ?? isi,
    gambar: gambar,
    tautan: tautan,
    mulai: mulai,
    selesai: selesai,
  );
}

class Kategori {
  const Kategori({required this.id, required this.nama, required this.konten, this.namaInggris});
  final int id;
  final String nama;
  final String? namaInggris;
  final List<Konten> konten;

  Kategori get _versiInggris =>
      Kategori(id: id, nama: namaInggris ?? nama, konten: [for (final c in konten) c._versiInggris]);
}

/// Layanan kamar yang bisa diminta tamu.
class LayananKamar {
  const LayananKamar({required this.id, required this.nama, this.namaInggris, this.ikon});
  final int id;
  final String nama;
  final String? namaInggris;

  /// Kunci ikon dari CMS (`handuk`, `bersih`, ...); null atau tidak dikenal = lonceng.
  final String? ikon;

  String tampil(Teks teks) => teks.inggris ? namaInggris ?? nama : nama;
}

class Konfigurasi {
  Konfigurasi._({
    required this.kodeProperti,
    required this.namaProperti,
    required this.alamat,
    required this.teksBerjalan,
    required this.warnaUtama,
    required this.warnaAksen,
    required this.salamSambutan,
    required this.zonaWaktu,
    required this.teks,
    required this.wifiNama,
    required this.wifiSandi,
    required this.logo,
    required this.gambarLatar,
    required this.slideLatar,
    required this.videoLatar,
    required this.kanal,
    required this.kategori,
    required this.layanan,
    this.salamInggris,
    this.teksBerjalanInggris,
  });

  final String kodeProperti;
  final String namaProperti;
  final String? alamat;
  final String? teksBerjalan;
  final String? warnaUtama;
  final String? warnaAksen;

  /// Teks sambutan; `{nama_tamu}` diganti nama tamu.
  final String salamSambutan;
  final String? salamInggris;
  final String? teksBerjalanInggris;
  final String zonaWaktu;

  /// Teks layar tamu menurut bahasa tampilan.
  final Teks teks;
  final String? wifiNama;
  final String? wifiSandi;
  final String? logo;
  final String? gambarLatar;

  /// Berisi dua gambar atau lebih bila latar berupa slide (termasuk [gambarLatar]); selain itu kosong.
  final List<String> slideLatar;

  /// Null bila latar memakai gambar. [gambarLatar] tetap ada sebagai cadangan.
  final String? videoLatar;
  final List<Kanal> kanal;
  final List<Kategori> kategori;

  /// Kosong = tombol Layanan Kamar tidak ditampilkan.
  final List<LayananKamar> layanan;

  /// Gambar yang diunduh sebelum konten ditampilkan. Video latar menyusul karena besar.
  Set<String> get media => {
    ?logo,
    ?gambarLatar,
    ...slideLatar,
    for (final k in kanal) ?k.logo,
    for (final k in kategori)
      for (final c in k.konten) ?c.gambar,
  };

  /// Isi dalam bahasa [kode] (`id` / `en`); null = bahasa bawaan properti. Teks Inggris yang tidak diisi
  /// admin memakai teks Indonesianya. Dipanggil pada konfigurasi asli, bukan pada hasilnya.
  Konfigurasi berbahasa(String? kode) {
    final tujuan = kode == null ? teks : Teks.dari(kode);
    final en = tujuan.inggris;
    return Konfigurasi._(
      kodeProperti: kodeProperti,
      namaProperti: namaProperti,
      alamat: alamat,
      teksBerjalan: en ? teksBerjalanInggris ?? teksBerjalan : teksBerjalan,
      warnaUtama: warnaUtama,
      warnaAksen: warnaAksen,
      salamSambutan: en ? salamInggris ?? salamSambutan : salamSambutan,
      zonaWaktu: zonaWaktu,
      teks: tujuan,
      wifiNama: wifiNama,
      wifiSandi: wifiSandi,
      logo: logo,
      gambarLatar: gambarLatar,
      slideLatar: slideLatar,
      videoLatar: videoLatar,
      kanal: kanal,
      kategori: en ? [for (final k in kategori) k._versiInggris] : kategori,
      layanan: layanan,
    );
  }

  /// Waktu setempat properti. Indonesia tidak mengenal waktu musim panas.
  DateTime waktuSetempat(DateTime sekarang) => sekarang.toUtc().add(
    Duration(
      hours: switch (zonaWaktu) {
        'WITA' => 8,
        'WIT' => 9,
        _ => 7,
      },
    ),
  );

  /// Kategori beserta konten yang sedang tayang; kategori kosong disembunyikan.
  List<Kategori> kategoriTayang(DateTime sekarang) {
    final hari = waktuSetempat(sekarang).toIso8601String().substring(0, 10);
    return [
      for (final k in kategori)
        if (k.konten.any((c) => c.tayang(hari)))
          Kategori(id: k.id, nama: k.nama, konten: [...k.konten.where((c) => c.tayang(hari))]),
    ];
  }

  /// Tanpa isi terbit: gaya Stayloka dengan nama properti saja.
  factory Konfigurasi.polos(String? kode, String? nama) => Konfigurasi.dariJson({
    'skema': skemaDikenal,
    'properti': {'kode': kode ?? '-', 'nama': nama},
  });

  /// FormatException bila bentuknya tidak bisa dipakai (termasuk skema yang lebih baru).
  factory Konfigurasi.dariJson(Map<String, dynamic> j) {
    final skema = j['skema'], properti = j['properti'];
    if (skema is! int || skema > skemaDikenal) throw const FormatException('skema tidak dikenal');
    if (properti is! Map || _teks(properti['kode']) == null) throw const FormatException('tanpa properti');
    final b = j['branding'] is Map ? j['branding'] as Map : const {};
    final konten = _daftar(j['konten']).toList();
    return Konfigurasi._(
      kodeProperti: properti['kode'] as String,
      namaProperti: _teks(properti['nama']) ?? '',
      alamat: _teks(b['alamat']),
      teksBerjalan: _teks(b['teks_berjalan']),
      warnaUtama: _teks(b['warna_utama']),
      warnaAksen: _teks(b['warna_aksen']),
      salamSambutan: _teks(b['salam_sambutan']) ?? salamBawaan,
      salamInggris: _teks(b['salam_sambutan_en']),
      teksBerjalanInggris: _teks(b['teks_berjalan_en']),
      zonaWaktu: _teks(b['zona_waktu']) ?? 'WIB',
      teks: Teks.dari(b['bahasa']),
      wifiNama: _teks(b['wifi_nama']),
      wifiSandi: _teks(b['wifi_sandi']),
      logo: _sha1(b['logo']),
      gambarLatar: _sha1(b['gambar_latar']),
      slideLatar: [for (final m in _daftar(b['latar_slide'])) ?_sha1(m)],
      videoLatar: b['latar_jenis'] == 'video' ? _sha1(b['latar_video']) : null,
      kanal: [
        for (final k in _daftar(j['kanal']))
          Kanal(
            nomor: k['nomor'] is int ? k['nomor'] as int : 0,
            nama: _teks(k['nama']) ?? '',
            sumber: _teks(k['sumber']) ?? '',
            nilai: _teks(k['nilai']) ?? '',
            logo: _sha1(k['logo']),
            simpanAkun: k['simpan_akun'] != false,
          ),
      ],
      kategori: [
        for (final k in _daftar(j['kategori']))
          Kategori(
            id: k['id'] is int ? k['id'] as int : 0,
            nama: _teks(k['nama']) ?? '',
            namaInggris: _teks(k['nama_en']),
            konten: [
              for (final c in konten)
                if (c['kategori_id'] == k['id'])
                  Konten(
                    id: c['id'] is int ? c['id'] as int : 0,
                    judul: _teks(c['judul']) ?? '',
                    isi: _teks(c['isi']),
                    judulInggris: _teks(c['judul_en']),
                    isiInggris: _teks(c['isi_en']),
                    gambar: _sha1(c['gambar']),
                    tautan: _teks(c['tautan']),
                    mulai: _teks(c['tayang_mulai']),
                    selesai: _teks(c['tayang_selesai']),
                  ),
            ],
          ),
      ],
      layanan: [
        for (final l in _daftar(j['layanan_kamar']))
          if (l['id'] is int && _teks(l['nama']) != null)
            LayananKamar(
              id: l['id'] as int,
              nama: l['nama'] as String,
              namaInggris: _teks(l['nama_en']),
              ikon: _teks(l['ikon']),
            ),
      ],
    );
  }
}
