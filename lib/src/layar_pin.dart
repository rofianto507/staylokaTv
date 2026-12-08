import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'logo.dart';
import 'sorot.dart';
import 'tema.dart';

/// Diminta sebelum setelan server dibuka pada TV yang sudah terpasang. PIN diatur owner di CMS (Branding).
class LayarPin extends StatefulWidget {
  const LayarPin({super.key, required this.periksa, required this.batal, required this.terkunci});

  /// Mengembalikan false bila PIN salah. Bila benar, layar ini diganti oleh setelan.
  final bool Function(String pin) periksa;
  final VoidCallback batal;
  final bool terkunci;

  /// Ditinggal tanpa tombol selama ini: kembali sendiri.
  static const diam = Duration(seconds: 30);

  @override
  State<LayarPin> createState() => _LayarPinState();
}

class _LayarPinState extends State<LayarPin> {
  static const _panjangMaks = 8;
  static final _angka = {
    for (final (i, k) in [
      LogicalKeyboardKey.digit0, LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, //
      LogicalKeyboardKey.digit3, LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6, LogicalKeyboardKey.digit7, LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ].indexed)
      k: '$i',
    for (final (i, k) in [
      LogicalKeyboardKey.numpad0, LogicalKeyboardKey.numpad1, LogicalKeyboardKey.numpad2, //
      LogicalKeyboardKey.numpad3, LogicalKeyboardKey.numpad4, LogicalKeyboardKey.numpad5,
      LogicalKeyboardKey.numpad6, LogicalKeyboardKey.numpad7, LogicalKeyboardKey.numpad8,
      LogicalKeyboardKey.numpad9,
    ].indexed)
      k: '$i',
  };

  String _isi = '';
  bool _salah = false;
  Timer? _diam;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_tombol);
    _tunggu();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_tombol);
    _diam?.cancel();
    super.dispose();
  }

  void _tunggu() {
    _diam?.cancel();
    _diam = Timer(LayarPin.diam, widget.batal);
  }

  /// Tombol angka di remote, bila ada.
  bool _tombol(KeyEvent e) {
    if (e is! KeyDownEvent) return false;
    _tunggu();
    final angka = _angka[e.logicalKey];
    if (angka == null) return false;
    _ketik(angka);
    return true;
  }

  void _ketik(String angka) {
    if (widget.terkunci || _isi.length >= _panjangMaks) return;
    setState(() {
      _isi += angka;
      _salah = false;
    });
  }

  void _hapus() {
    if (_isi.isEmpty) return;
    setState(() => _isi = _isi.substring(0, _isi.length - 1));
  }

  void _masuk() {
    if (_isi.isEmpty || widget.terkunci) return;
    if (!widget.periksa(_isi)) {
      setState(() {
        _isi = '';
        _salah = true;
      });
    }
  }

  Widget _kunci(String label, VoidCallback tekan, {bool awal = false}) {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Sorot(
        awal: awal,
        sudut: 16,
        onTap: () {
          _tunggu();
          tekan();
        },
        child: Container(
          width: 170,
          height: 92,
          color: Warna.kartu,
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(fontSize: label.length > 1 ? 30 : 44, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pesan = widget.terkunci ? 'Terlalu banyak percobaan. Tunggu 1 menit.' : (_salah ? 'PIN salah.' : '');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (sudah, _) {
        if (!sudah) widget.batal();
      },
      child: Kanvas(
        child: Stack(
          children: [
            const Align(alignment: Alignment.bottomRight, child: LogoStayloka(ukuran: 30)),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('PIN setelan', style: TextStyle(fontSize: 56, fontWeight: FontWeight.w700)),
                  SizedBox(
                    height: 90,
                    child: Center(
                      child: Text(
                        '●' * _isi.length,
                        style: const TextStyle(fontSize: 44, letterSpacing: 14, color: Warna.pelita),
                      ),
                    ),
                  ),
                  for (final baris in const [
                    ['1', '2', '3'],
                    ['4', '5', '6'],
                    ['7', '8', '9'],
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [for (final a in baris) _kunci(a, () => _ketik(a), awal: a == '1')],
                    ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [_kunci('Hapus', _hapus), _kunci('0', () => _ketik('0')), _kunci('Masuk', _masuk)],
                  ),
                  SizedBox(
                    height: 70,
                    child: Center(
                      child: Text(pesan, style: const TextStyle(fontSize: 30, color: Warna.sambut)),
                    ),
                  ),
                  _kunci('Batal', widget.batal),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
