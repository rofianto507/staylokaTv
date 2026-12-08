/// Slide gambar latar. Lama tampil dan animasinya sama untuk semua properti.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

const lamaSlide = Duration(seconds: 8);
const lamaPudar = Duration(seconds: 1);

ImageProvider _penyedia(File berkas) => ResizeImage(FileImage(berkas), width: 1920);

/// Menampilkan [berkas] bergantian: gambar baru memudar masuk di atas gambar sebelumnya.
class SlideLatar extends StatefulWidget {
  const SlideLatar(this.berkas, {super.key});

  final List<File> berkas;

  @override
  State<SlideLatar> createState() => _SlideLatarState();
}

class _SlideLatarState extends State<SlideLatar> with SingleTickerProviderStateMixin {
  late final _pudar = AnimationController(vsync: this, duration: lamaPudar, value: 1);
  Timer? _ganti;
  int _kini = 0;
  int? _lalu;

  @override
  void initState() {
    super.initState();
    _ganti = Timer.periodic(lamaSlide, (_) {
      setState(() {
        _lalu = _kini;
        _kini = (_kini + 1) % widget.berkas.length;
      });
      _pudar.forward(from: 0);
      _siapkan();
    });
    // Gambar sebelumnya dilepas sesudah tertutup penuh
    _pudar.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _lalu = null);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _siapkan());
  }

  /// Gambar berikutnya dibuka lebih awal, supaya pergantian tidak tersendat di TV yang lambat.
  void _siapkan() {
    if (!mounted) return;
    precacheImage(_penyedia(widget.berkas[(_kini + 1) % widget.berkas.length]), context, onError: (_, _) {});
  }

  @override
  void dispose() {
    _ganti?.cancel();
    _pudar.dispose();
    super.dispose();
  }

  Widget _gambar(int i) => Image(
    key: ValueKey(widget.berkas[i].path),
    image: _penyedia(widget.berkas[i]),
    fit: BoxFit.cover,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) => const SizedBox(),
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      if (_lalu != null) _gambar(_lalu!),
      FadeTransition(key: ValueKey('slide $_kini'), opacity: _pudar, child: _gambar(_kini)),
    ],
  );
}
