import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'bahasa.dart';
import 'konfigurasi.dart';
import 'layar.dart';
import 'layar_pin.dart';
import 'layar_setelan.dart';
import 'layar_tamu.dart';
import 'pengendali.dart';
import 'perangkat.dart';
import 'tema.dart';

/// Urutan tombol remote untuk membuka setelan dari layar mana saja (juga tombol Menu).
/// Dipakai teknisi; tamu tidak melihat tombol apa pun di layar terpasang.
const urutanSetelan = [
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
];

class AplikasiStayloka extends StatefulWidget {
  const AplikasiStayloka({
    super.key,
    required this.pengendali,
    this.jam = DateTime.now,
    this.perangkat = const Perangkat(),
  });

  final Pengendali pengendali;
  final DateTime Function() jam;
  final Perangkat perangkat;

  @override
  State<AplikasiStayloka> createState() => _AplikasiStaylokaState();
}

class _AplikasiStaylokaState extends State<AplikasiStayloka> {
  final _tekan = <LogicalKeyboardKey>[];
  late final AppLifecycleListener _hidup;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_tombol);
    widget.perangkat.dengarHome(widget.pengendali.tombolHome);
    _hidup = AppLifecycleListener(onResume: widget.pengendali.bangun);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_tombol);
    widget.perangkat.dengarHome(null);
    _hidup.dispose();
    super.dispose();
  }

  bool _tombol(KeyEvent e) {
    if (e is! KeyDownEvent || const [Layar.setelan, Layar.pin].contains(widget.pengendali.layar)) return false;
    _tekan.add(e.logicalKey);
    if (_tekan.length > urutanSetelan.length) _tekan.removeAt(0);
    final cocok =
        _tekan.length == urutanSetelan.length &&
        List.generate(urutanSetelan.length, (i) => _tekan[i] == urutanSetelan[i]).every((x) => x);
    if (cocok || e.logicalKey == LogicalKeyboardKey.contextMenu) {
      _tekan.clear();
      widget.pengendali.bukaSetelan();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Stayloka TV',
      debugShowCheckedModeBanner: false,
      theme: temaStayloka,
      // Tombol OK remote Android TV dikirim sebagai "select"
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
      },
      home: ListenableBuilder(listenable: widget.pengendali, builder: (context, _) => _layar()),
    );
  }

  Widget _layar() {
    final p = widget.pengendali;
    final isi = p.konfigurasiTamu;
    return switch (p.layar) {
      Layar.memuat => const LayarMemuat(),
      Layar.pin => LayarPin(periksa: p.periksaPin, batal: p.tutupPin, terkunci: p.pinTerkunci),
      Layar.setelan => LayarSetelan(
        awal: p.setelan,
        simpan: p.simpanSetelan,
        video: p.videoAktif,
        ubahVideo: p.ubahVideo,
        perangkat: widget.perangkat,
        batal: p.sudahDiatur ? p.tutupSetelan : null,
      ),
      Layar.kode => LayarKode(kode: p.kode ?? '', bukaSetelan: p.bukaSetelan),
      Layar.terpasang when p.sambutan != null => LayarSambutan(
        key: ValueKey(p.sambutan),
        konfigurasi: isi ?? Konfigurasi.polos(p.status?.kodeProperti, p.status?.namaProperti),
        gudang: p.gudang,
        nomorKamar: p.status?.nomorKamar ?? '',
        namaTamu: p.sambutan!.namaTamu,
        cuaca: p.cuaca,
        mulai: p.tutupSambutan,
        video: p.videoAktif,
        jam: widget.jam,
      ),
      Layar.terpasang when p.pesanTamu.isNotEmpty => LayarPesan(
        key: ValueKey(p.pesanTamu.first.id),
        konfigurasi: isi ?? Konfigurasi.polos(p.status?.kodeProperti, p.status?.namaProperti),
        gudang: p.gudang,
        nomorKamar: p.status?.nomorKamar ?? '',
        pesan: p.pesanTamu.first.teks,
        cuaca: p.cuaca,
        tutup: p.tutupPesan,
        video: p.videoAktif,
        jam: widget.jam,
      ),
      Layar.terpasang when isi != null => LayarTamu(
        key: ValueKey(p.sesi),
        video: p.videoAktif,
        perangkat: widget.perangkat,
        konfigurasi: isi,
        gantiBahasa: p.gantiBahasa,
        cuaca: p.cuaca,
        gudang: p.gudang,
        nomorKamar: p.status?.nomorKamar ?? '',
        jam: widget.jam,
        permintaan: p.permintaan,
        minta: p.mintaLayanan,
      ),
      Layar.terpasang => LayarTerpasang(
        namaProperti: p.status?.namaProperti ?? '',
        nomorKamar: p.status?.nomorKamar ?? '',
      ),
      Layar.tidakTersedia => LayarTidakTersedia(
        namaProperti: p.status?.namaProperti,
        teks: isi?.teks ?? Teks.indonesia,
      ),
      Layar.galat => LayarGalat(pesan: p.pesan ?? '', cobaLagi: p.putaran, bukaSetelan: p.bukaSetelan),
    };
  }
}
