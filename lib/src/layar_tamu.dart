/// Layar untuk tamu: Beranda, daftar informasi per kategori, dan detail (docs/RANCANGAN_TV.html).
library;

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'berjalan.dart';
import 'gudang.dart';
import 'konfigurasi.dart';
import 'logo.dart';
import 'model.dart';
import 'perangkat.dart';
import 'slide.dart';
import 'sorot.dart';
import 'tema.dart';
import 'video.dart';

enum _Halaman { beranda, daftar, detail, siaran, layanan }

/// Warna dan gambar milik properti.
class _Gaya {
  _Gaya(this.k, this.gudang, {this.video = true})
    : utama = _warna(k.warnaUtama) ?? Warna.malam,
      aksen = _warna(k.warnaAksen) ?? Warna.sambut;

  final Konfigurasi k;
  final Gudang gudang;
  final bool video;
  final Color utama;
  final Color aksen;

  /// Teks di atas warna aksen: warna utama bila cukup kontras, kalau tidak hitam atau putih.
  Color get diAksen {
    final a = aksen.computeLuminance(), u = utama.computeLuminance();
    final kontras = (a > u ? a + 0.05 : u + 0.05) / (a > u ? u + 0.05 : a + 0.05);
    if (kontras >= 3) return utama;
    return a > 0.35 ? Colors.black : Colors.white;
  }

  File? berkas(String? sidik) {
    if (sidik == null) return null;
    final f = gudang.berkas(sidik);
    return f.existsSync() ? f : null;
  }

  static Color? _warna(String? hex) {
    final cocok = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(hex ?? '');
    return cocok == null ? null : Color(0xFF000000 | int.parse(cocok[1]!, radix: 16));
  }
}

const _warnaKartu = [
  [Color(0xFF2A9FC9), Color(0xFF0B5F86)],
  [Color(0xFFD9783B), Color(0xFF8A3A14)],
  [Color(0xFF8A63C9), Color(0xFF4A2A85)],
  [Color(0xFF4AA86B), Color(0xFF1D6A3A)],
];
// Gelap tembus pandang: tulisan putih tetap terbaca di atas foto terang maupun gelap
const _kartu = Color(0x73000000);

/// Warna tulisan penanda. Tetap, tidak ikut branding, supaya selalu terbaca.
const _penanda = Warna.pelita;

String _inisial(String nama) {
  final kata = nama.split(RegExp(r'\s+')).where((k) => k.isNotEmpty).toList();
  if (kata.isEmpty) return '';
  final dua = kata.length > 1 ? kata[0].characters.first + kata[1].characters.first : kata[0].characters.take(2).string;
  return dua.toUpperCase();
}

class LayarTamu extends StatefulWidget {
  const LayarTamu({
    super.key,
    required this.konfigurasi,
    required this.gudang,
    required this.nomorKamar,
    this.jam = DateTime.now,
    this.video = true,
    this.perangkat = const Perangkat(),
    this.permintaan,
    this.minta,
    this.gantiBahasa,
    this.cuaca,
  });

  final Konfigurasi konfigurasi;
  final Gudang gudang;
  final String nomorKamar;
  final DateTime Function() jam;
  final bool video;
  final Perangkat perangkat;

  /// Status permintaan per id layanan; null = kamar belum check-in.
  final Map<int, String>? permintaan;
  final Future<bool> Function(int layananId)? minta;

  /// Null = tanpa tombol ganti bahasa.
  final VoidCallback? gantiBahasa;
  final Cuaca? cuaca;

  @override
  State<LayarTamu> createState() => _LayarTamuState();
}

class _LayarTamuState extends State<LayarTamu> {
  late final Timer _detik;
  _Halaman _halaman = _Halaman.beranda;
  int? _kategori; // terakhir dibuka, supaya fokus kembali ke tempatnya
  int? _konten;
  int? _kanal; // nomor kanal terakhir dibuka
  bool _dariLayanan = false; // fokus kembali ke tombol Layanan Kamar
  String? _pesan;
  Timer? _hapusPesan;

  @override
  void initState() {
    super.initState();
    // Jam di layar, juga masa tayang konten yang berganti hari
    _detik = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _detik.cancel();
    _hapusPesan?.cancel();
    super.dispose();
  }

  void _kembali() {
    // Di Beranda tombol Kembali diabaikan: tamu tidak boleh keluar dari aplikasi tanpa sengaja
    if (_halaman == _Halaman.beranda) return;
    setState(() => _halaman = _halaman == _Halaman.detail ? _Halaman.daftar : _Halaman.beranda);
  }

  Future<void> _bukaKanal(Kanal kanal) async {
    setState(() {
      _kanal = kanal.nomor;
      _kategori = null;
      _pesan = null;
      _dariLayanan = false;
    });
    if (kanal.sumber == 'iptv') {
      setState(() => _halaman = _Halaman.siaran);
      return;
    }
    final pesan = await widget.perangkat.buka(kanal, widget.konfigurasi.teks);
    if (pesan == null || !mounted) return;
    setState(() => _pesan = pesan);
    _hapusPesan?.cancel();
    _hapusPesan = Timer(const Duration(seconds: 5), () => setState(() => _pesan = null));
  }

  @override
  Widget build(BuildContext context) {
    final gaya = _Gaya(widget.konfigurasi, widget.gudang, video: widget.video);
    final sekarang = widget.jam();
    final kategori = widget.konfigurasi.kategoriTayang(sekarang);
    final waktu = widget.konfigurasi.waktuSetempat(sekarang);
    final aktif = kategori.where((k) => k.id == _kategori).firstOrNull;
    final indeks = aktif?.konten.indexWhere((c) => c.id == _konten) ?? -1;

    // Konten bisa hilang saat sedang dibuka (terbit baru atau masa tayang habis)
    var halaman = _halaman;
    if (halaman == _Halaman.detail && indeks < 0) halaman = _Halaman.daftar;
    if (halaman == _Halaman.daftar && kategori.isEmpty) halaman = _Halaman.beranda;
    // Tombol hanya ada bila hotel punya layanan dan kamarnya terisi
    final permintaan = widget.permintaan, minta = widget.minta;
    final bisaMinta = widget.konfigurasi.layanan.isNotEmpty && permintaan != null && minta != null;
    if (halaman == _Halaman.layanan && !bisaMinta) halaman = _Halaman.beranda;

    // Siaran memenuhi layar, tanpa latar hotel (dan videonya)
    if (halaman == _Halaman.siaran) {
      final iptv = [...widget.konfigurasi.kanal.where((k) => k.sumber == 'iptv')];
      final awal = iptv.indexWhere((k) => k.nomor == _kanal);
      if (awal >= 0) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (sudah, _) {
            if (!sudah) _kembali();
          },
          child: LayarSiaran(kanal: iptv, awal: awal, berganti: (k) => _kanal = k.nomor, teks: widget.konfigurasi.teks),
        );
      }
      halaman = _Halaman.beranda;
    }

    final teks = widget.konfigurasi.teks;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (sudah, _) {
        if (!sudah) _kembali();
      },
      child: _Panggung(
        gaya: gaya,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PitaAtas(
              gaya: gaya,
              judul: switch (halaman) {
                _Halaman.beranda => widget.konfigurasi.namaProperti,
                _Halaman.layanan => teks.layananKamar,
                _ => teks.informasiHotel,
              },
              nomorKamar: widget.nomorKamar,
              waktu: waktu,
              cuaca: widget.cuaca,
            ),
            Expanded(
              child: switch (halaman) {
                _Halaman.beranda => _Beranda(
                  key: const ValueKey('beranda'),
                  gaya: gaya,
                  kategori: kategori,
                  fokusKategori: _kategori,
                  fokusKanal: _kanal,
                  bukaKanal: _bukaKanal,
                  pesan: _pesan,
                  buka: (k) => setState(() {
                    _kategori = k.id;
                    _konten = null;
                    _dariLayanan = false;
                    _halaman = _Halaman.daftar;
                  }),
                  gantiBahasa: widget.gantiBahasa,
                  fokusLayanan: _dariLayanan,
                  bukaLayanan: !bisaMinta
                      ? null
                      : () => setState(() {
                          _kategori = null;
                          _pesan = null;
                          _dariLayanan = true;
                          _halaman = _Halaman.layanan;
                        }),
                ),
                _Halaman.layanan => _Layanan(
                  key: const ValueKey('layanan'),
                  gaya: gaya,
                  permintaan: permintaan!,
                  minta: minta!,
                ),
                _Halaman.daftar => _Daftar(
                  key: const ValueKey('daftar'),
                  gaya: gaya,
                  kategori: kategori,
                  aktif: aktif ?? kategori.first,
                  fokusKonten: _konten,
                  pilih: (k) => setState(() {
                    _kategori = k.id;
                    _konten = null;
                  }),
                  baca: (c) => setState(() {
                    _kategori = (aktif ?? kategori.first).id;
                    _konten = c.id;
                    _halaman = _Halaman.detail;
                  }),
                ),
                _Halaman.siaran => const SizedBox(), // ditangani di atas
                _Halaman.detail => _Detail(
                  key: ValueKey('detail $_konten'),
                  gaya: gaya,
                  kategori: aktif!,
                  indeks: indeks,
                  pindah: (i) => setState(() => _konten = aktif.konten[i].id),
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Latar hotel (foto atau warna) di belakang isi layar.
class _Panggung extends StatelessWidget {
  const _Panggung({required this.gaya, required this.child});

  final _Gaya gaya;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final latar = gaya.berkas(gaya.k.gambarLatar);
    final video = gaya.video ? gaya.berkas(gaya.k.videoLatar) : null;
    final slide = [for (final sidik in gaya.k.slideLatar) ?gaya.berkas(sidik)];
    // Warna utama yang terang digelapkan lebih jauh
    final gelap = Color.lerp(gaya.utama, Colors.black, 0.65 + 0.2 * gaya.utama.computeLuminance())!;
    return Kanvas(
      latar: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(gaya.utama, Colors.white, 0.10)!, gaya.utama, gelap],
      ),
      belakang: latar == null && video == null
          ? null
          : Stack(
              fit: StackFit.expand,
              children: [
                if (slide.length > 1)
                  SlideLatar(slide, key: ValueKey(slide.map((f) => f.path).join('|')))
                else if (latar != null)
                  Image.file(latar, fit: BoxFit.cover, cacheWidth: 1920, errorBuilder: (_, _, _) => const SizedBox()),
                if (video != null) VideoLatar(video, key: ValueKey(video.path)),
                // Lapisan gelap agar teks terbaca di atas foto apa pun
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        gelap.withValues(alpha: 0.84),
                        gelap.withValues(alpha: 0.64),
                        gelap.withValues(alpha: 0.5),
                      ],
                    ),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x80000000), Color(0x00000000), Color(0x00000000), Color(0x99000000)],
                      stops: [0, 0.25, 0.72, 1],
                    ),
                  ),
                ),
              ],
            ),
      jarak: const EdgeInsets.fromLTRB(80, 48, 80, 56),
      child: child,
    );
  }
}

class _Wifi extends StatelessWidget {
  const _Wifi(this.gaya);

  final _Gaya gaya;

  @override
  Widget build(BuildContext context) {
    final k = gaya.k;
    if (k.wifiNama == null) return const SizedBox();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
      decoration: BoxDecoration(color: const Color(0xA6000000), borderRadius: BorderRadius.circular(40)),
      child: Text.rich(
        TextSpan(
          children: [
            const TextSpan(
              text: 'Wi-Fi  ',
              style: TextStyle(color: _penanda, fontWeight: FontWeight.w700),
            ),
            TextSpan(text: [k.wifiNama, ?k.wifiSandi].join('  ·  ')),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 26),
      ),
    );
  }
}

/// Sambutan sesudah check-in. Tetap tampil sampai tamu menekan OK: tamu bisa baru tiba lama kemudian.
class LayarSambutan extends StatefulWidget {
  const LayarSambutan({
    super.key,
    required this.konfigurasi,
    required this.gudang,
    required this.nomorKamar,
    required this.namaTamu,
    required this.mulai,
    this.jam = DateTime.now,
    this.video = true,
    this.cuaca,
  });

  final Konfigurasi konfigurasi;
  final Gudang gudang;
  final String nomorKamar;
  final String namaTamu;
  final VoidCallback mulai;
  final DateTime Function() jam;
  final bool video;
  final Cuaca? cuaca;

  @override
  State<LayarSambutan> createState() => _LayarSambutanState();
}

class _LayarSambutanState extends State<LayarSambutan> {
  late final Timer _detik;

  @override
  void initState() {
    super.initState();
    // Jam tetap berjalan selama sambutan menunggu tamu
    _detik = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _detik.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gaya = _Gaya(widget.konfigurasi, widget.gudang, video: widget.video);
    final waktu = widget.konfigurasi.waktuSetempat(widget.jam());
    // Nama tamu di baris sendiri bila salam berbentuk "..., {nama_tamu}"
    final teks = widget.konfigurasi.teks;
    final salam = teks
        .salam(widget.konfigurasi.salamSambutan)
        .replaceFirst(', {nama_tamu}', ',\n{nama_tamu}')
        .replaceAll('{nama_tamu}', widget.namaTamu);
    return PopScope(
      canPop: false,
      child: _Panggung(
        gaya: gaya,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PitaAtas(
              gaya: gaya,
              judul: widget.konfigurasi.namaProperti,
              nomorKamar: widget.nomorKamar,
              waktu: waktu,
              cuaca: widget.cuaca,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teks.kamar(widget.nomorKamar).toUpperCase(),
                      style: const TextStyle(fontSize: 34, letterSpacing: 5, color: _penanda),
                    ),
                    const SizedBox(height: 22),
                    // Salam atau nama yang panjang diperkecil, tidak dipotong
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          salam,
                          style: const TextStyle(fontSize: 120, fontWeight: FontWeight.w800, height: 1.1),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Sorot(
                  awal: true,
                  sudut: 18,
                  onTap: widget.mulai,
                  child: Container(
                    color: gaya.aksen,
                    padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 20),
                    child: Text(
                      teks.mulai,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: gaya.diAksen),
                    ),
                  ),
                ),
                const SizedBox(width: 30),
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: _Wifi(gaya)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Pesan dari resepsionis. Tetap tampil sampai tamu menekan OK: tamu bisa sedang di luar kamar.
class LayarPesan extends StatefulWidget {
  const LayarPesan({
    super.key,
    required this.konfigurasi,
    required this.gudang,
    required this.nomorKamar,
    required this.pesan,
    required this.tutup,
    this.jam = DateTime.now,
    this.video = true,
    this.cuaca,
  });

  final Konfigurasi konfigurasi;
  final Gudang gudang;
  final String nomorKamar;
  final String pesan;
  final VoidCallback tutup;
  final DateTime Function() jam;
  final bool video;
  final Cuaca? cuaca;

  @override
  State<LayarPesan> createState() => _LayarPesanState();
}

class _LayarPesanState extends State<LayarPesan> {
  late final Timer _detik;

  @override
  void initState() {
    super.initState();
    // Jam tetap berjalan selama pesan menunggu tamu
    _detik = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _detik.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gaya = _Gaya(widget.konfigurasi, widget.gudang, video: widget.video);
    final waktu = widget.konfigurasi.waktuSetempat(widget.jam());
    final teks = widget.konfigurasi.teks;
    return PopScope(
      canPop: false,
      child: _Panggung(
        gaya: gaya,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PitaAtas(
              gaya: gaya,
              judul: widget.konfigurasi.namaProperti,
              nomorKamar: widget.nomorKamar,
              waktu: waktu,
              cuaca: widget.cuaca,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 30),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teks.pesanResepsionis.toUpperCase(),
                      style: const TextStyle(fontSize: 34, letterSpacing: 5, color: _penanda),
                    ),
                    const SizedBox(height: 22),
                    // Pesan panjang diperkecil sampai muat, tidak dipotong
                    Flexible(
                      child: LayoutBuilder(
                        builder: (context, batas) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: SizedBox(
                            width: batas.maxWidth,
                            child: Text(
                              widget.pesan,
                              style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w700, height: 1.25),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                Sorot(
                  awal: true,
                  sudut: 18,
                  onTap: widget.tutup,
                  child: Container(
                    color: gaya.aksen,
                    padding: const EdgeInsets.symmetric(horizontal: 56, vertical: 20),
                    child: Text(
                      teks.ok,
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: gaya.diAksen),
                    ),
                  ),
                ),
                const SizedBox(width: 30),
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: _Wifi(gaya)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Kiri: logo, judul, nomor kamar. Kanan: jam dan tanggal, lalu cuaca bila ada.
class _PitaAtas extends StatelessWidget {
  const _PitaAtas({required this.gaya, required this.judul, required this.nomorKamar, required this.waktu, this.cuaca});

  final _Gaya gaya;
  final String judul;
  final String nomorKamar;

  /// Waktu setempat properti.
  final DateTime waktu;
  final Cuaca? cuaca;

  @override
  Widget build(BuildContext context) {
    final logo = gaya.berkas(gaya.k.logo);
    final inisial = Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: gaya.aksen, borderRadius: BorderRadius.circular(20)),
      child: Text(
        _inisial(gaya.k.namaProperti),
        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: gaya.diAksen),
      ),
    );
    return Row(
      children: [
        if (logo == null)
          inisial
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220, maxHeight: 84),
            child: Image.file(logo, height: 84, fit: BoxFit.contain, errorBuilder: (_, _, _) => inisial),
          ),
        const SizedBox(width: 28),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                judul,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w700),
              ),
              Text(
                gaya.k.teks.kamar(nomorKamar),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 24, color: Warna.redup),
              ),
            ],
          ),
        ),
        const SizedBox(width: 28),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(gaya.k.teks.jam(waktu), style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w600, height: 1)),
            const SizedBox(height: 6),
            Text(gaya.k.teks.tanggal(waktu), style: const TextStyle(fontSize: 24, color: Warna.redup)),
          ],
        ),
        if (cuaca != null) ...[
          const SizedBox(width: 32),
          Container(width: 3, height: 84, color: Colors.white30),
          const SizedBox(width: 32),
          _KolomCuaca(cuaca!, inggris: gaya.k.teks.inggris),
        ],
      ],
    );
  }
}

/// Suhu dan keterangan cuaca. Tulisan BMKG wajib ada: syarat pemakaian datanya.
class _KolomCuaca extends StatelessWidget {
  const _KolomCuaca(this.cuaca, {required this.inggris});

  final Cuaca cuaca;
  final bool inggris;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _IkonCuaca(cuaca.ikon, malam: cuaca.malam),
            const SizedBox(width: 16),
            Text('${cuaca.suhu}°', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w600, height: 1)),
          ],
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: inggris ? cuaca.teksInggris ?? cuaca.teks : cuaca.teks),
              const TextSpan(
                text: '  ·  BMKG',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: _penanda),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 24, color: Warna.redup),
        ),
      ],
    );
  }
}

class _IkonCuaca extends StatelessWidget {
  const _IkonCuaca(this.kunci, {required this.malam});

  final String? kunci;
  final bool malam;

  @override
  Widget build(BuildContext context) {
    const ukuran = 56.0;
    // Material tidak punya ikon "cerah berawan" siang hari: matahari ditumpuk awan
    if (kunci == 'cerah_berawan' && !malam) {
      return const SizedBox(
        width: ukuran,
        height: ukuran,
        child: Stack(
          children: [
            Positioned(top: 0, right: 0, child: Icon(Icons.wb_sunny, size: 36, color: _penanda)),
            Positioned(bottom: 0, left: 0, child: Icon(Icons.cloud, size: 46, color: Colors.white)),
          ],
        ),
      );
    }
    final ikon = switch (kunci) {
      'cerah' => malam ? Icons.nightlight_round : Icons.wb_sunny,
      'cerah_berawan' => Icons.nights_stay,
      'hujan' => Icons.umbrella,
      'petir' => Icons.thunderstorm,
      'kabut' => Icons.foggy,
      _ => Icons.cloud,
    };
    return Icon(ikon, size: ukuran, color: kunci == 'cerah' && !malam ? _penanda : Colors.white);
  }
}

/// Baris mendatar yang bergeser mengikuti fokus.
class _Rel extends StatelessWidget {
  const _Rel({required this.judul, required this.tinggi, required this.children});

  final String judul;
  final double tinggi;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          judul,
          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600, color: Warna.redup),
        ),
        const SizedBox(height: 20),
        SizedBox(
          height: tinggi,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final (i, anak) in children.indexed) ...[if (i > 0) const SizedBox(width: 24), anak],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Beranda extends StatelessWidget {
  const _Beranda({
    super.key,
    required this.gaya,
    required this.kategori,
    required this.fokusKategori,
    required this.buka,
    required this.fokusKanal,
    required this.bukaKanal,
    required this.pesan,
    required this.fokusLayanan,
    required this.bukaLayanan,
    required this.gantiBahasa,
  });

  final _Gaya gaya;
  final List<Kategori> kategori;
  final int? fokusKategori;
  final ValueChanged<Kategori> buka;
  final int? fokusKanal;
  final ValueChanged<Kanal> bukaKanal;

  /// Kenapa kanal tidak bisa dibuka.
  final String? pesan;

  final bool fokusLayanan;

  /// Null = tanpa tombol Layanan Kamar.
  final VoidCallback? bukaLayanan;
  final VoidCallback? gantiBahasa;

  @override
  Widget build(BuildContext context) {
    final k = gaya.k;
    final kembaliKeKategori = kategori.any((x) => x.id == fokusKategori);
    final kanalAwal = max(0, k.kanal.indexWhere((x) => x.nomor == fokusKanal));
    final kembaliKeLayanan = fokusLayanan && bukaLayanan != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (k.kanal.isNotEmpty) ...[
          const SizedBox(height: 42),
          _Rel(
            judul: gaya.k.teks.kanalTv,
            tinggi: 160,
            children: [
              for (final (i, kanal) in k.kanal.indexed)
                Sorot(
                  awal: i == kanalAwal && !kembaliKeKategori && !kembaliKeLayanan,
                  onTap: () => bukaKanal(kanal),
                  child: _KartuKanal(gaya: gaya, kanal: kanal, urutan: i),
                ),
            ],
          ),
        ],
        if (kategori.isNotEmpty) ...[
          const SizedBox(height: 42),
          _Rel(
            judul: gaya.k.teks.informasiHotel,
            tinggi: 230,
            children: [
              for (final (i, x) in kategori.indexed)
                Sorot(
                  awal: kembaliKeKategori ? x.id == fokusKategori : k.kanal.isEmpty && i == 0 && !kembaliKeLayanan,
                  onTap: () => buka(x),
                  child: _KartuFoto(
                    lebar: 384,
                    tinggi: 230,
                    foto: gaya.berkas(x.konten.map((c) => c.gambar).nonNulls.firstOrNull),
                    urutan: i,
                    judul: x.nama,
                    keterangan: gaya.k.teks.jumlahInformasi(x.konten.length),
                  ),
                ),
            ],
          ),
        ],
        Expanded(
          child: Center(
            child: pesan == null ? null : Text(pesan!, style: const TextStyle(fontSize: 32, color: Colors.white)),
          ),
        ),
        if (k.teksBerjalan != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 28),
            decoration: BoxDecoration(color: _kartu, borderRadius: BorderRadius.circular(18)),
            child: TeksBerjalan(
              k.teksBerjalan!,
              key: ValueKey(k.teksBerjalan),
              gaya: const TextStyle(fontSize: 32, color: Colors.white),
            ),
          ),
          const SizedBox(height: 22),
        ],
        Row(
          children: [
            if (bukaLayanan != null) ...[
              Sorot(
                key: const ValueKey('tombol layanan'),
                awal: kembaliKeLayanan || (k.kanal.isEmpty && kategori.isEmpty),
                sudut: 40,
                onTap: bukaLayanan,
                child: Container(
                  color: gaya.aksen,
                  padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.room_service, size: 30, color: gaya.diAksen),
                      const SizedBox(width: 12),
                      Text(
                        k.teks.layananKamar,
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: gaya.diAksen),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 24),
            ],
            if (gantiBahasa != null) ...[
              Sorot(
                key: const ValueKey('tombol bahasa'),
                awal: bukaLayanan == null && k.kanal.isEmpty && kategori.isEmpty,
                sudut: 40,
                onTap: gantiBahasa,
                child: _TombolBahasa(inggris: k.teks.inggris),
              ),
              const SizedBox(width: 24),
            ],
            Expanded(
              child: Align(alignment: Alignment.centerLeft, child: _Wifi(gaya)),
            ),
            const SizedBox(width: 30),
            // Petunjuk tombol memberi tempat untuk tombol Layanan Kamar
            if (bukaLayanan == null) ...[
              _Petunjuk([('◀ ▶ ▲ ▼', gaya.k.teks.pilih), ('OK', gaya.k.teks.buka)]),
              const SizedBox(width: 22),
            ],
            const Text('Powered by', style: TextStyle(fontSize: 22, color: Warna.redup)),
            const SizedBox(width: 12),
            const LogoStayloka(ukuran: 28),
          ],
        ),
      ],
    );
  }
}

/// Bahasa yang sedang dipakai ditonjolkan; OK menggantinya.
class _TombolBahasa extends StatelessWidget {
  const _TombolBahasa({required this.inggris});

  final bool inggris;

  @override
  Widget build(BuildContext context) {
    TextSpan pilihan(String kode, bool aktif) => TextSpan(
      text: kode,
      style: TextStyle(color: aktif ? _penanda : Warna.redup, fontWeight: aktif ? FontWeight.w800 : FontWeight.w400),
    );
    return Container(
      color: const Color(0xA6000000),
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.language, size: 30, color: Colors.white),
          const SizedBox(width: 12),
          Text.rich(
            TextSpan(children: [pilihan('ID', !inggris), pilihan('  |  ', false), pilihan('EN', inggris)]),
            style: const TextStyle(fontSize: 26),
          ),
        ],
      ),
    );
  }
}

const _ikonLayanan = {
  'handuk': Icons.bathtub,
  'bersih': Icons.cleaning_services,
  'minum': Icons.local_drink,
  'telepon': Icons.phone_in_talk,
  'bantal': Icons.bed,
  'mandi': Icons.soap,
  'laundry': Icons.local_laundry_service,
  'makan': Icons.restaurant,
  'kopi': Icons.local_cafe,
  'perbaikan': Icons.build,
  'taksi': Icons.local_taxi,
};

/// Pilihan layanan kamar. OK pertama memilih, OK kedua mengirim, supaya tidak terkirim tanpa sengaja.
class _Layanan extends StatefulWidget {
  const _Layanan({super.key, required this.gaya, required this.permintaan, required this.minta});

  final _Gaya gaya;
  final Map<int, String> permintaan;
  final Future<bool> Function(int layananId) minta;

  @override
  State<_Layanan> createState() => _LayananState();
}

class _LayananState extends State<_Layanan> {
  int? _dipilih; // menunggu OK kedua
  final _mengirim = <int>{};
  bool _gagal = false;

  Future<void> _tekan(int id) async {
    final status = widget.permintaan[id];
    // Yang belum selesai tidak perlu dikirim lagi
    if (status == 'baru' || status == 'diproses' || _mengirim.contains(id)) return;
    if (_dipilih != id) {
      setState(() {
        _dipilih = id;
        _gagal = false;
      });
      return;
    }
    setState(() {
      _dipilih = null;
      _mengirim.add(id);
    });
    final sampai = await widget.minta(id);
    if (!mounted) return;
    setState(() {
      _mengirim.remove(id);
      _gagal = !sampai;
    });
  }

  @override
  Widget build(BuildContext context) {
    final gaya = widget.gaya;
    final teks = gaya.k.teks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 40),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 30,
              runSpacing: 30,
              children: [
                for (final (i, layanan) in gaya.k.layanan.indexed)
                  Sorot(
                    key: ValueKey(layanan.id),
                    awal: i == 0,
                    skala: 1.03,
                    onFokus: () {
                      if (_dipilih != null && _dipilih != layanan.id) setState(() => _dipilih = null);
                    },
                    onTap: () => _tekan(layanan.id),
                    child: _KartuLayanan(
                      gaya: gaya,
                      nama: layanan.tampil(teks),
                      ikon: _ikonLayanan[layanan.ikon] ?? Icons.room_service,
                      dipilih: _dipilih == layanan.id,
                      keterangan: _mengirim.contains(layanan.id)
                          ? teks.mengirim
                          : _dipilih == layanan.id
                          ? teks.tekanLagi
                          : switch (widget.permintaan[layanan.id]) {
                              'baru' => '✓  ${teks.terkirim}',
                              'diproses' => teks.diproses,
                              'selesai' => teks.selesai,
                              _ => null,
                            },
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (_gagal) ...[
          Text(
            teks.tidakTerkirim,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 32, color: Colors.white),
          ),
          const SizedBox(height: 22),
        ],
        _Petunjuk([('◀ ▶ ▲ ▼', teks.pilih), ('OK', teks.kirim), (teks.kembali, teks.keBeranda)]),
      ],
    );
  }
}

class _KartuLayanan extends StatelessWidget {
  const _KartuLayanan({
    required this.gaya,
    required this.nama,
    required this.ikon,
    required this.dipilih,
    this.keterangan,
  });

  final _Gaya gaya;
  final String nama;
  final IconData ikon;
  final bool dipilih;
  final String? keterangan;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Dua kartu per baris mengisi lebar layar
      width: 845,
      height: 230,
      color: dipilih ? gaya.aksen : _kartu,
      padding: const EdgeInsets.symmetric(horizontal: 40),
      child: Row(
        children: [
          Container(
            width: 130,
            height: 130,
            decoration: BoxDecoration(color: dipilih ? gaya.diAksen : gaya.aksen, shape: BoxShape.circle),
            child: Icon(ikon, size: 70, color: dipilih ? gaya.aksen : gaya.diAksen),
          ),
          const SizedBox(width: 36),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: dipilih ? gaya.diAksen : Colors.white,
                  ),
                ),
                if (keterangan != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    keterangan!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 30, color: dipilih ? gaya.diAksen : _penanda),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuKanal extends StatelessWidget {
  const _KartuKanal({required this.gaya, required this.kanal, required this.urutan});

  final _Gaya gaya;
  final Kanal kanal;
  final int urutan;

  @override
  Widget build(BuildContext context) {
    final logo = gaya.berkas(kanal.logo);
    final lencana = Container(
      width: 70,
      height: 70,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: _warnaKartu[urutan % _warnaKartu.length][1], shape: BoxShape.circle),
      child: Text(_inisial(kanal.nama), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
    );
    return Container(
      width: 218,
      height: 160,
      color: _kartu,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (logo == null)
            lencana
          else
            Image.file(logo, width: 120, height: 70, fit: BoxFit.contain, errorBuilder: (_, _, _) => lencana),
          const SizedBox(height: 12),
          Text(kanal.nama, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26)),
        ],
      ),
    );
  }
}

/// Kartu bergambar dengan judul di bawah; tanpa foto memakai warna.
class _KartuFoto extends StatelessWidget {
  const _KartuFoto({
    required this.lebar,
    required this.tinggi,
    required this.foto,
    required this.urutan,
    required this.judul,
    this.keterangan,
  });

  final double lebar;
  final double tinggi;
  final File? foto;
  final int urutan;
  final String judul;
  final String? keterangan;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: lebar,
      height: tinggi,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _warnaKartu[urutan % _warnaKartu.length],
              ),
            ),
          ),
          if (foto != null)
            Image.file(foto!, fit: BoxFit.cover, cacheWidth: 640, errorBuilder: (_, _, _) => const SizedBox()),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xD1000000), Color(0x73000000), Color(0x00000000)],
                stops: [0, 0.45, 0.75],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, height: 1.2),
                ),
                if (keterangan != null)
                  Text(
                    keterangan!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 22, color: Warna.redup),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Daftar extends StatefulWidget {
  const _Daftar({
    super.key,
    required this.gaya,
    required this.kategori,
    required this.aktif,
    required this.fokusKonten,
    required this.pilih,
    required this.baca,
  });

  final _Gaya gaya;
  final List<Kategori> kategori;
  final Kategori aktif;
  final int? fokusKonten;
  final ValueChanged<Kategori> pilih;
  final ValueChanged<Konten> baca;

  @override
  State<_Daftar> createState() => _DaftarState();
}

class _DaftarState extends State<_Daftar> {
  final _rel = <int, FocusNode>{};
  final _pertama = FocusNode();

  @override
  void dispose() {
    for (final n in _rel.values) {
      n.dispose();
    }
    _pertama.dispose();
    super.dispose();
  }

  FocusNode _nodeKategori(int id) => _rel[id] ??= FocusNode();

  @override
  Widget build(BuildContext context) {
    final gaya = widget.gaya;
    final konten = widget.aktif.konten;
    final dariDetail = konten.any((c) => c.id == widget.fokusKonten);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final k in widget.kategori)
                        CallbackShortcuts(
                          bindings: {const SingleActivator(LogicalKeyboardKey.arrowRight): _pertama.requestFocus},
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 14),
                            child: Sorot(
                              node: _nodeKategori(k.id),
                              awal: !dariDetail && k.id == widget.aktif.id,
                              sudut: 18,
                              skala: 1.03,
                              onFokus: () {
                                if (k.id != widget.aktif.id) widget.pilih(k);
                              },
                              child: _ItemKategori(gaya: gaya, kategori: k, aktif: k.id == widget.aktif.id),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 40),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Wrap(
                    spacing: 30,
                    runSpacing: 30,
                    children: [
                      for (final (i, c) in konten.indexed)
                        CallbackShortcuts(
                          key: ValueKey(c.id),
                          // Dari kolom pertama, kiri kembali ke kategori yang sedang dibuka (bukan yang sejajar)
                          bindings: {
                            if (i % 3 == 0)
                              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                                  _nodeKategori(widget.aktif.id).requestFocus(),
                          },
                          child: Sorot(
                            node: i == 0 ? _pertama : null,
                            awal: c.id == widget.fokusKonten,
                            skala: 1.03,
                            onTap: () => widget.baca(c),
                            child: _KartuFoto(
                              lebar: 390,
                              tinggi: 320,
                              foto: gaya.berkas(c.gambar),
                              urutan: i,
                              judul: c.judul,
                              keterangan: c.isi?.split('\n').first,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _Petunjuk([
          ('◀ ▶ ▲ ▼', gaya.k.teks.pilih),
          ('OK', gaya.k.teks.baca),
          (gaya.k.teks.kembali, gaya.k.teks.keBeranda),
        ]),
      ],
    );
  }
}

class _ItemKategori extends StatelessWidget {
  const _ItemKategori({required this.gaya, required this.kategori, required this.aktif});

  final _Gaya gaya;
  final Kategori kategori;
  final bool aktif;

  @override
  Widget build(BuildContext context) {
    final warna = aktif ? gaya.diAksen : Warna.redup;
    final tebal = aktif ? FontWeight.w700 : FontWeight.w400;
    return Container(
      color: aktif ? gaya.aksen : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 20),
      child: Row(
        children: [
          Expanded(
            child: Text(
              kategori.nama,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 34, fontWeight: tebal, color: warna),
            ),
          ),
          Text('${kategori.konten.length}', style: TextStyle(fontSize: 28, color: warna)),
        ],
      ),
    );
  }
}

class _Detail extends StatefulWidget {
  const _Detail({super.key, required this.gaya, required this.kategori, required this.indeks, required this.pindah});

  final _Gaya gaya;
  final Kategori kategori;
  final int indeks;
  final ValueChanged<int> pindah;

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  final _gulung = ScrollController();
  final _node = FocusNode();
  bool _adaLanjutan = false; // masih ada teks di bawah yang belum terlihat

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _gulung.dispose();
    _node.dispose();
    super.dispose();
  }

  void _geser(double jarak) {
    if (!_gulung.hasClients) return;
    _gulung.animateTo(
      (_gulung.offset + jarak).clamp(0, _gulung.position.maxScrollExtent),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  bool _ukur(ScrollMetrics ukuran) {
    final ada = ukuran.extentAfter > 1;
    if (ada != _adaLanjutan) setState(() => _adaLanjutan = ada);
    return false;
  }

  void _keSamping(int arah) {
    final i = widget.indeks + arah;
    if (i >= 0 && i < widget.kategori.konten.length) widget.pindah(i);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.kategori.konten[widget.indeks];
    final foto = widget.gaya.berkas(c.gambar);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _keSamping(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _keSamping(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _geser(-180),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _geser(180),
      },
      child: Focus(
        focusNode: _node,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 50),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (foto != null) ...[
                    SizedBox(
                      width: 960,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Image.file(
                              foto,
                              width: 960,
                              height: 540,
                              fit: BoxFit.cover,
                              cacheWidth: 1280,
                              errorBuilder: (_, _, _) => const SizedBox(width: 960, height: 540),
                            ),
                          ),
                          if (c.tautan != null)
                            // Mengisi sisa tinggi di bawah foto; diperkecil bila layarnya pendek
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 22),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.topLeft,
                                  child: _Qr(c.tautan!, widget.gaya.k.teks.pindaiQr),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 64),
                  ],
                  Flexible(
                    child: ConstrainedBox(
                      // Tanpa foto, baris teks tidak dibiarkan selebar layar
                      constraints: const BoxConstraints(maxWidth: 1300),
                      // Bidang gelap: teks tetap terbaca di atas bagian foto latar yang terang
                      child: Container(
                        padding: const EdgeInsets.all(36),
                        decoration: BoxDecoration(color: _kartu, borderRadius: BorderRadius.circular(26)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${widget.kategori.nama.toUpperCase()}  ·  '
                              '${widget.indeks + 1} / ${widget.kategori.konten.length}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 28, letterSpacing: 3, color: _penanda),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              c.judul,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800, height: 1.1),
                            ),
                            const SizedBox(height: 24),
                            // Teks panjang bergulir; garis gulir dan bagian bawah yang memudar menandai lanjutannya
                            Expanded(
                              child: NotificationListener<ScrollMetricsNotification>(
                                onNotification: (n) => _ukur(n.metrics),
                                child: NotificationListener<ScrollUpdateNotification>(
                                  onNotification: (n) => _ukur(n.metrics),
                                  child: RawScrollbar(
                                    controller: _gulung,
                                    thumbVisibility: true,
                                    thickness: 8,
                                    radius: const Radius.circular(4),
                                    thumbColor: Colors.white54,
                                    child: ShaderMask(
                                      blendMode: BlendMode.dstIn,
                                      shaderCallback: (kotak) => LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.white,
                                          Colors.white,
                                          _adaLanjutan ? Colors.transparent : Colors.white,
                                        ],
                                        stops: const [0, 0.82, 1],
                                      ).createShader(kotak),
                                      child: SingleChildScrollView(
                                        controller: _gulung,
                                        padding: const EdgeInsets.only(right: 28),
                                        child: Text(
                                          c.isi ?? '',
                                          style: const TextStyle(fontSize: 32, height: 1.5, color: Warna.redup),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (foto == null && c.tautan != null) ...[
                              const SizedBox(height: 22),
                              _Qr(c.tautan!, widget.gaya.k.teks.pindaiQr),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _Petunjuk([
              ('◀ ▶', widget.gaya.k.teks.sebelumSesudah),
              ('▲ ▼', widget.gaya.k.teks.gulir),
              (widget.gaya.k.teks.kembali, widget.gaya.k.teks.keDaftar),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Kode QR di atas bidang putih (syarat agar bisa dipindai) beserta ajakannya.
class _Qr extends StatelessWidget {
  const _Qr(this.alamat, this.ajakan);

  final String alamat;
  final String ajakan;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 32, 10),
      decoration: BoxDecoration(color: _kartu, borderRadius: BorderRadius.circular(22)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: QrImageView(
              data: alamat,
              size: 190,
              padding: const EdgeInsets.all(14),
              backgroundColor: Colors.white,
              errorStateBuilder: (_, _) => const SizedBox.square(dimension: 190),
            ),
          ),
          const SizedBox(width: 28),
          Text(ajakan, style: const TextStyle(fontSize: 32, color: Colors.white)),
        ],
      ),
    );
  }
}

class _Petunjuk extends StatelessWidget {
  const _Petunjuk(this.isi);

  final List<(String, String)> isi;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (tombol, arti) in isi) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              border: Border.all(color: Warna.redup, width: 2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(tombol, style: const TextStyle(fontSize: 20, color: Warna.redup)),
          ),
          const SizedBox(width: 10),
          Text(arti, style: const TextStyle(fontSize: 24, color: Warna.redup)),
          const SizedBox(width: 28),
        ],
      ],
    );
  }
}
