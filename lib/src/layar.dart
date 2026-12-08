import 'bahasa.dart';
import 'package:flutter/material.dart';

import 'logo.dart';
import 'tema.dart';

/// Isi di tengah layar, dengan tombol di bawahnya bila ada.
class _Pusat extends StatelessWidget {
  const _Pusat({required this.children, this.latar = Kanvas.latarStayloka});

  final List<Widget> children;
  final Gradient latar;

  @override
  Widget build(BuildContext context) {
    return Kanvas(
      latar: latar,
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    );
  }
}

const _judul = TextStyle(fontSize: 66, fontWeight: FontWeight.w700, color: Colors.white);
const _keterangan = TextStyle(fontSize: 38, height: 1.45, color: Warna.redup);

/// Layar pembuka (brand kit hlm. 7).
class LayarMemuat extends StatelessWidget {
  const LayarMemuat({super.key});

  @override
  Widget build(BuildContext context) {
    return const _Pusat(
      children: [
        IkonStayloka(ukuran: 300),
        SizedBox(height: 24),
        KataStayloka(ukuran: 120),
        SizedBox(height: 16),
        Text('Sambut tamu di setiap layar.', style: _keterangan),
        SizedBox(height: 60),
        SizedBox(width: 48, height: 48, child: CircularProgressIndicator(color: Warna.pelita, strokeWidth: 5)),
      ],
    );
  }
}

class LayarKode extends StatelessWidget {
  const LayarKode({super.key, required this.kode, required this.bukaSetelan});

  final String kode;
  final VoidCallback bukaSetelan;

  @override
  Widget build(BuildContext context) {
    return _Pusat(
      children: [
        const LogoStayloka(),
        const SizedBox(height: 50),
        const Text('Hubungkan TV ini', style: _judul),
        const SizedBox(height: 10),
        Text(
          kode,
          style: const TextStyle(fontSize: 210, fontWeight: FontWeight.w800, letterSpacing: 24, color: Colors.white),
        ),
        const SizedBox(height: 16),
        const Text(
          'Masukkan kode ini di CMS Stayloka (Properti → Pasang TV) dan pilih kamarnya.\n'
          'Kode berlaku 15 menit dan berganti sendiri.',
          textAlign: TextAlign.center,
          style: _keterangan,
        ),
        const SizedBox(height: 60),
        TombolTv(label: 'Setelan', onPressed: bukaSetelan, autofocus: true),
      ],
    );
  }
}

/// Layar bawaan: sudah dipasang, tetapi belum ada konten terbit yang bisa ditampilkan.
class LayarTerpasang extends StatelessWidget {
  const LayarTerpasang({super.key, required this.namaProperti, required this.nomorKamar});

  final String namaProperti;
  final String nomorKamar;

  @override
  Widget build(BuildContext context) {
    // Tombol Kembali diabaikan di layar yang dilihat tamu
    return PopScope(canPop: false, child: _isi());
  }

  Widget _isi() {
    return Kanvas(
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(namaProperti, textAlign: TextAlign.center, style: _judul),
                const SizedBox(height: 24),
                Text(
                  'Kamar $nomorKamar',
                  style: const TextStyle(fontSize: 128, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ],
            ),
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Powered by', style: TextStyle(fontSize: 24, color: Warna.redup)),
                SizedBox(width: 12),
                LogoStayloka(ukuran: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dibaca tamu: pesan netral, tanpa tombol.
class LayarTidakTersedia extends StatelessWidget {
  const LayarTidakTersedia({super.key, this.namaProperti, this.teks = Teks.indonesia});

  final String? namaProperti;
  final Teks teks;

  @override
  Widget build(BuildContext context) {
    return PopScope(canPop: false, child: _isi());
  }

  Widget _isi() {
    return _Pusat(
      latar: Kanvas.latarMerah,
      children: [
        if (namaProperti != null) ...[
          Text(namaProperti!, textAlign: TextAlign.center, style: _keterangan),
          const SizedBox(height: 40),
        ],
        Text(teks.layananTidakTersedia, textAlign: TextAlign.center, style: _judul),
        const SizedBox(height: 26),
        Text(teks.hubungiResepsionis, style: _keterangan),
      ],
    );
  }
}

class LayarGalat extends StatelessWidget {
  const LayarGalat({super.key, required this.pesan, required this.cobaLagi, required this.bukaSetelan});

  final String pesan;
  final VoidCallback cobaLagi;
  final VoidCallback bukaSetelan;

  @override
  Widget build(BuildContext context) {
    return _Pusat(
      children: [
        const LogoStayloka(),
        const SizedBox(height: 60),
        const Text('Belum terhubung', style: _judul),
        const SizedBox(height: 26),
        Text(pesan, textAlign: TextAlign.center, style: _keterangan),
        const SizedBox(height: 70),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TombolTv(label: 'Coba lagi', onPressed: cobaLagi, autofocus: true),
            const SizedBox(width: 30),
            TombolTv(label: 'Setelan', onPressed: bukaSetelan),
          ],
        ),
      ],
    );
  }
}
