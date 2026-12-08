import 'package:flutter/material.dart';

/// Warna brand kit Stayloka. Layar sebelum TV terpasang selalu memakai warna ini.
abstract final class Warna {
  static const malam = Color(0xFF17224D);
  static const malamTua = Color(0xFF0B1129);
  static const sambut = Color(0xFFFF6B4A);
  static const pelita = Color(0xFFFFC857);
  static const redup = Color(0xB8FFFFFF);
  static const kartu = Color(0x1AFFFFFF);
}

final temaStayloka = ThemeData(
  useMaterial3: true,
  fontFamily: 'PlusJakartaSans',
  brightness: Brightness.dark,
  colorScheme: ColorScheme.fromSeed(seedColor: Warna.malam, brightness: Brightness.dark),
  scaffoldBackgroundColor: Warna.malamTua,
);

/// Semua layar digambar pada kanvas 1920×1080 lalu diskalakan ke ukuran TV,
/// sehingga ukurannya sama dengan rancangan (docs/RANCANGAN_TV.html).
class Kanvas extends StatelessWidget {
  const Kanvas({
    super.key,
    required this.child,
    this.latar = latarStayloka,
    this.belakang,
    this.jarak = const EdgeInsets.all(80),
  });

  static const latarStayloka = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomRight,
    colors: [Color(0xFF223269), Warna.malam, Warna.malamTua],
  );
  static const latarMerah = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [Color(0xFF280A05), Color(0xFF45170F)],
  );

  final Widget child;
  final Gradient latar;

  /// Mengisi seluruh layar di belakang kanvas (foto latar).
  final Widget? belakang;
  final EdgeInsets jarak;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(gradient: latar),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ?belakang,
          Center(
            child: FittedBox(
              child: SizedBox(
                width: 1920,
                height: 1080,
                // 80 px dari tepi: sebagian TV memotong pinggir layar (overscan)
                // Material memberi gaya teks dasar; tanpanya teks tampil bergaris bawah kuning
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(padding: jarak, child: child),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol untuk remote: fokus ditandai bingkai putih tebal, tidak hanya warna.
class TombolTv extends StatefulWidget {
  const TombolTv({super.key, required this.label, required this.onPressed, this.autofocus = false});

  final String label;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  State<TombolTv> createState() => _TombolTvState();
}

class _TombolTvState extends State<TombolTv> {
  bool _fokus = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _fokus ? 1.05 : 1,
      duration: const Duration(milliseconds: 120),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _fokus ? Colors.white : Colors.transparent, width: 6),
        ),
        child: TextButton(
          autofocus: widget.autofocus,
          onPressed: widget.onPressed,
          onFocusChange: (f) => setState(() => _fokus = f),
          style: TextButton.styleFrom(
            backgroundColor: _fokus ? Warna.sambut : Warna.kartu,
            foregroundColor: _fokus ? Warna.malam : Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 52, vertical: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          child: Text(widget.label, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700)),
        ),
      ),
    );
  }
}
