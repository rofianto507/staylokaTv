/// Teks berjalan di Beranda. Kecepatannya sama untuk semua properti.
library;

import 'package:flutter/material.dart';

/// Piksel kanvas (1920×1080) per detik.
const lajuTeks = 110.0;

/// Satu baris teks yang bergerak dari kanan ke kiri, berulang.
class TeksBerjalan extends StatefulWidget {
  const TeksBerjalan(this.teks, {super.key, required this.gaya});

  final String teks;
  final TextStyle gaya;

  @override
  State<TeksBerjalan> createState() => _TeksBerjalanState();
}

class _TeksBerjalanState extends State<TeksBerjalan> with SingleTickerProviderStateMixin {
  late final _gerak = AnimationController(vsync: this);

  /// Durasi satu putaran bergantung pada panjang teks dan lebar bidangnya.
  void _atur(double jarak) {
    final lama = Duration(milliseconds: (jarak / lajuTeks * 1000).round());
    if (_gerak.duration == lama && _gerak.isAnimating) return;
    _gerak
      ..duration = lama
      ..repeat();
  }

  @override
  void dispose() {
    _gerak.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gaya = DefaultTextStyle.of(context).style.merge(widget.gaya);
    final ukur = TextPainter(
      text: TextSpan(text: widget.teks, style: gaya),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final lebarTeks = ukur.width, tinggi = ukur.height;
    ukur.dispose();

    return LayoutBuilder(
      builder: (context, batas) {
        _atur(batas.maxWidth + lebarTeks);
        return SizedBox(
          height: tinggi,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _gerak,
              // Teks digambar sekali, hanya posisinya yang berubah: ringan untuk TV murah
              child: RepaintBoundary(
                child: Text(widget.teks, style: gaya, maxLines: 1, softWrap: false),
              ),
              builder: (context, anak) => OverflowBox(
                alignment: Alignment.centerLeft,
                maxWidth: double.infinity,
                child: Transform.translate(
                  offset: Offset(batas.maxWidth - (batas.maxWidth + lebarTeks) * _gerak.value, 0),
                  child: anak,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
