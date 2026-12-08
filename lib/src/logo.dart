/// Logo "Jendela Nusantara" (Brand Kit v1 hlm. 3), versi latar gelap: kelopak gelap dan kata "stay" putih.
/// Path disalin apa adanya dari stayloka-ikon.svg (kanvas 100×100). Jangan diregangkan, diputar, atau diberi bayangan.
library;

import 'package:flutter/material.dart';

import 'tema.dart';

class IkonStayloka extends StatelessWidget {
  const IkonStayloka({super.key, required this.ukuran});

  final double ukuran;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(ukuran), painter: const _Kelopak());
}

class _Kelopak extends CustomPainter {
  const _Kelopak();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final putih = Paint()..color = Colors.white;
    final sambut = Paint()..color = Warna.sambut;

    canvas.drawPath(
      Path()
        ..moveTo(47, 47)
        ..lineTo(25, 47)
        ..cubicTo(13, 47, 9, 36, 9, 9)
        ..cubicTo(36, 9, 47, 13, 47, 25)
        ..close(),
      putih,
    );
    canvas.drawPath(
      Path()
        ..moveTo(53, 47)
        ..lineTo(53, 25)
        ..cubicTo(53, 13, 64, 9, 91, 9)
        ..cubicTo(91, 36, 87, 47, 75, 47)
        ..close(),
      sambut,
    );
    canvas.drawPath(
      Path()
        ..moveTo(47, 53)
        ..lineTo(47, 75)
        ..cubicTo(47, 87, 36, 91, 9, 91)
        ..cubicTo(9, 64, 13, 53, 25, 53)
        ..close(),
      sambut,
    );
    canvas.drawPath(
      Path()
        ..moveTo(53, 53)
        ..lineTo(75, 53)
        ..cubicTo(87, 53, 91, 64, 91, 91)
        ..cubicTo(64, 91, 53, 87, 53, 75)
        ..close(),
      putih,
    );
    canvas.drawCircle(const Offset(50, 50), 5, Paint()..color = Warna.pelita);
  }

  @override
  bool shouldRepaint(_Kelopak lama) => false;
}

class KataStayloka extends StatelessWidget {
  const KataStayloka({super.key, required this.ukuran});

  final double ukuran;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      const TextSpan(
        children: [
          TextSpan(
            text: 'stay',
            style: TextStyle(color: Colors.white),
          ),
          TextSpan(
            text: 'loka',
            style: TextStyle(color: Warna.pelita),
          ),
        ],
      ),
      style: TextStyle(fontSize: ukuran, fontWeight: FontWeight.w800, height: 1.1, letterSpacing: -ukuran * 0.01),
    );
  }
}

/// Ikon di kiri kata (lockup mendatar). [ukuran] adalah ukuran huruf.
class LogoStayloka extends StatelessWidget {
  const LogoStayloka({super.key, this.ukuran = 48});

  final double ukuran;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IkonStayloka(ukuran: ukuran * 1.6),
        SizedBox(width: ukuran * 0.3),
        KataStayloka(ukuran: ukuran),
      ],
    );
  }
}
