enum StatusPasang { menunggu, terpasang, dilepas }

/// Isi jawaban /status.
class StatusTv {
  const StatusTv({
    required this.pasang,
    this.kodePasangan,
    this.kodeProperti,
    this.namaProperti,
    this.nomorKamar,
    this.layanan,
    this.versiTerbit = 0,
    this.pinSetelan,
  });

  final StatusPasang pasang;
  final String? kodePasangan;
  final String? kodeProperti;
  final String? namaProperti;
  final String? nomorKamar;
  final String? layanan;
  final int versiTerbit;

  /// Diminta sebelum setelan dibuka; diatur owner di CMS.
  final String? pinSetelan;

  bool get layananAktif => layanan == 'aktif';

  factory StatusTv.dariJson(Map<String, dynamic> j) {
    final pasang = StatusPasang.values.asNameMap()[j['status_pasang']];
    if (pasang == null) throw const FormatException('status_pasang tidak dikenal');
    final properti = j['properti'], kamar = j['kamar'];
    return StatusTv(
      pasang: pasang,
      kodePasangan: j['kode_pasangan'] as String?,
      kodeProperti: properti is Map ? properti['kode'] as String? : null,
      namaProperti: properti is Map ? properti['nama'] as String? : null,
      nomorKamar: kamar is Map ? kamar['nomor']?.toString() : null,
      layanan: j['layanan'] as String?,
      versiTerbit: j['versi_terbit'] is int ? j['versi_terbit'] as int : 0,
      pinSetelan: j['pin_setelan'] is String && (j['pin_setelan'] as String).isNotEmpty
          ? j['pin_setelan'] as String
          : null,
    );
  }

  /// Disimpan supaya TV yang menyala tanpa jaringan tetap tahu kamarnya.
  Map<String, dynamic> keJson() => {
    'status_pasang': pasang.name,
    'properti': {'kode': kodeProperti, 'nama': namaProperti},
    'kamar': {'nomor': nomorKamar},
    'layanan': layanan,
    'versi_terbit': versiTerbit,
    'pin_setelan': pinSetelan,
  };
}

/// Perintah dari /detak. [isi] bisa memuat nama tamu: jangan disimpan atau dicatat ke log.
class Perintah {
  const Perintah(this.id, this.jenis, this.isi);
  final int id;
  final String jenis;
  final Map<String, dynamic> isi;

  static List<Perintah> daftarDari(Object? j) => [
    if (j is List)
      for (final p in j.whereType<Map>())
        if (p['id'] is int && p['jenis'] is String)
          Perintah(p['id'] as int, p['jenis'] as String, p['isi'] is Map ? (p['isi'] as Map).cast() : const {}),
  ]..sort((a, b) => a.id.compareTo(b.id));
}

/// Status permintaan layanan tamu yang sedang menginap, per id layanan (`baru`, `diproses`, `selesai`).
/// Null = kamar belum check-in, jadi tidak ada yang bisa diminta.
Map<int, String>? permintaanDari(Object? j) => j is! List
    ? null
    : {
        for (final p in j.whereType<Map>())
          if (p['layanan_id'] is int && p['status'] is String) p['layanan_id'] as int: p['status'] as String,
      };

/// Prakiraan BMKG untuk jam ini, dari /detak.
class Cuaca {
  const Cuaca({required this.suhu, required this.teks, this.teksInggris, this.ikon, this.malam = false});
  final int suhu;
  final String teks;
  final String? teksInggris;

  /// `cerah`, `cerah_berawan`, `berawan`, `hujan`, `petir`, `kabut`.
  final String? ikon;
  final bool malam;

  /// Null bila tidak ada atau tidak lengkap: kolom cuaca disembunyikan.
  static Cuaca? dari(Object? j) {
    if (j is! Map) return null;
    final suhu = j['suhu'], teks = j['teks'], inggris = j['teks_en'];
    if (suhu is! num || teks is! String || teks.isEmpty) return null;
    return Cuaca(
      suhu: suhu.round(),
      teks: teks,
      teksInggris: inggris is String && inggris.isNotEmpty ? inggris : null,
      ikon: j['ikon'] is String ? j['ikon'] as String : null,
      malam: j['malam'] == true,
    );
  }
}

/// Hasil perintah yang sudah dijalankan, disimpan supaya tidak dijalankan dua kali.
class HasilPerintah {
  const HasilPerintah(this.berhasil, [this.pesan]);
  final bool berhasil;
  final String? pesan;
}

/// Alamat server. Nama database hanya dipakai untuk server di jaringan lokal (uji coba): server di
/// internet memilih database dari nama domainnya (stayloka.selstudio.id → stayloka).
class Setelan {
  const Setelan(this.server, [this.database = '']);

  static const bawaan = Setelan('https://stayloka.selstudio.id');

  final String server;

  /// Kosong = tidak dikirim.
  final String database;

  /// Setelan tersimpan dari versi lama masih menyertakan database untuk server internet.
  Setelan rapikan() => lokal(server) ? this : Setelan(server);

  /// Merapikan alamat isian. Mengembalikan pesan galat bila tidak bisa dipakai.
  /// http hanya boleh untuk jaringan lokal (uji coba), karena token TV ikut terkirim.
  static ({Setelan? setelan, String? galat}) periksa(String server, String database) {
    final uri = _urai(server);
    if (uri == null) return (setelan: null, galat: 'Alamat server tidak benar.');
    if (!lokal(server)) {
      if (uri.scheme == 'http') return (setelan: null, galat: 'Alamat internet harus memakai https.');
      return (setelan: Setelan(uri.origin), galat: null);
    }
    final db = database.trim();
    if (db.isEmpty) return (setelan: null, galat: 'Nama database wajib diisi.');
    return (setelan: Setelan(uri.origin, db), galat: null);
  }

  /// Benar untuk localhost dan alamat IP jaringan lokal.
  static bool lokal(String server) {
    final host = _urai(server)?.host;
    if (host == null) return false;
    if (host == 'localhost') return true;
    final a = host.split('.').map(int.tryParse).toList();
    if (a.length != 4 || a.contains(null)) return false;
    return a[0] == 10 || a[0] == 127 || (a[0] == 192 && a[1] == 168) || (a[0] == 172 && a[1]! >= 16 && a[1]! <= 31);
  }

  static Uri? _urai(String server) {
    var alamat = server.trim();
    if (alamat.isNotEmpty && !alamat.contains('://')) alamat = 'https://$alamat';
    final uri = Uri.tryParse(alamat);
    if (uri == null || uri.host.isEmpty || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
    return uri;
  }
}
