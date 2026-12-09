/// Video latar dan pemutar kanal IPTV.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import 'bahasa.dart';
import 'konfigurasi.dart';
import 'tema.dart';

/// Video latar: berulang tanpa suara. Selama belum siap atau bila gagal, tidak menggambar apa pun,
/// sehingga gambar latar di belakangnya yang tampil.
class VideoLatar extends StatefulWidget {
  const VideoLatar(this.berkas, {super.key});

  final File berkas;

  @override
  State<VideoLatar> createState() => _VideoLatarState();
}

class _VideoLatarState extends State<VideoLatar> {
  VideoPlayerController? _video;
  // Naik setiap kali video dinyalakan atau dilepas, untuk membatalkan penyiapan yang sudah usang
  int _giliran = 0;
  // Selama tertutup aplikasi lain, pemutar dilepas: TV ber-RAM kecil membutuhkan memori dan dekodernya
  late final AppLifecycleListener _daur;

  @override
  void initState() {
    super.initState();
    _daur = AppLifecycleListener(onHide: _lepas, onShow: _mulai);
    _mulai();
  }

  void _lepas() {
    _giliran++;
    final video = _video;
    if (video == null) return;
    setState(() => _video = null);
    unawaited(video.dispose().catchError((_) {}));
  }

  Future<void> _mulai() async {
    final giliran = ++_giliran;
    final video = VideoPlayerController.file(
      widget.berkas,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      // Sengaja tekstur (bawaan), bukan platformView: seluruh isi layar digambar di atas video ini,
      // dan di TV RAM 1 GB platformView membuatnya tersendat
    );
    try {
      await video.initialize();
      await video.setVolume(0);
      await video.setLooping(true);
      await video.play();
    } on Object {
      unawaited(video.dispose().catchError((_) {}));
      return;
    }
    if (!mounted || giliran != _giliran) {
      await video.dispose();
      return;
    }
    setState(() => _video = video);
  }

  @override
  void dispose() {
    _daur.dispose();
    _video?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    if (video == null) return const SizedBox();
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: video.value.size.width, height: video.value.size.height, child: VideoPlayer(video)),
    );
  }
}

/// Alamat yang bisa dibuka pemutar. RTP dibaca sebagai UDP (pemutar tidak mengenal rtp://).
Uri alamatSiaran(String nilai) => Uri.parse(nilai.replaceFirst(RegExp('^rtp://', caseSensitive: false), 'udp://'));

/// Layar penuh satu kanal IPTV. ▲▼ atau tombol kanal berpindah kanal, OK menampilkan namanya.
class LayarSiaran extends StatefulWidget {
  const LayarSiaran({
    super.key,
    required this.kanal,
    required this.awal,
    required this.berganti,
    this.teks = Teks.indonesia,
  });

  final Teks teks;

  /// Hanya kanal IPTV.
  final List<Kanal> kanal;
  final int awal;
  final ValueChanged<Kanal> berganti;

  static const ulangiSetelah = Duration(seconds: 10);
  static const lamaNama = Duration(seconds: 4);

  @override
  State<LayarSiaran> createState() => _LayarSiaranState();
}

class _LayarSiaranState extends State<LayarSiaran> {
  final _node = FocusNode();
  late int _indeks = widget.awal;
  VideoPlayerController? _video;
  bool _gagal = false;
  bool _tampilNama = true;
  Timer? _nama;
  Timer? _ulang;

  Kanal get _kanal => widget.kanal[_indeks];

  @override
  void initState() {
    super.initState();
    _putar();
    _perlihatkanNama();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _node.requestFocus();
    });
  }

  @override
  void dispose() {
    _nama?.cancel();
    _ulang?.cancel();
    _video?.dispose();
    _node.dispose();
    super.dispose();
  }

  Future<void> _putar() async {
    _ulang?.cancel();
    final lama = _video;
    _video = null;
    unawaited(lama?.dispose().catchError((_) {}));
    if (mounted) setState(() => _gagal = false);

    VideoPlayerController? video;
    try {
      // Digambar langsung ke permukaan Android (bukan tekstur Flutter): lebih ringan di TV
      video = VideoPlayerController.networkUrl(alamatSiaran(_kanal.nilai), viewType: VideoViewType.platformView);
      _video = video;
      await video.initialize();
      // Kanal sudah diganti selagi menunggu
      if (!mounted || _video != video) return;
      video.addListener(() {
        if (mounted && _video == video && video!.value.hasError) _putus();
      });
      await video.play();
      setState(() {});
    } on Object {
      if (mounted && _video == video) _putus();
    }
  }

  void _putus() {
    if (_gagal) return;
    setState(() => _gagal = true);
    _ulang = Timer(LayarSiaran.ulangiSetelah, _putar);
  }

  void _perlihatkanNama() {
    _nama?.cancel();
    setState(() => _tampilNama = true);
    _nama = Timer(LayarSiaran.lamaNama, () => setState(() => _tampilNama = false));
  }

  void _pindah(int arah) {
    _indeks = (_indeks + arah) % widget.kanal.length;
    widget.berganti(_kanal);
    _perlihatkanNama();
    _putar();
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;
    final siap = video != null && video.value.isInitialized && !_gagal;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _pindah(1),
        const SingleActivator(LogicalKeyboardKey.channelUp): () => _pindah(1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _pindah(-1),
        const SingleActivator(LogicalKeyboardKey.channelDown): () => _pindah(-1),
        const SingleActivator(LogicalKeyboardKey.select): _perlihatkanNama,
        const SingleActivator(LogicalKeyboardKey.enter): _perlihatkanNama,
      },
      child: Focus(
        focusNode: _node,
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (siap)
                Center(
                  child: AspectRatio(aspectRatio: video.value.aspectRatio, child: VideoPlayer(video)),
                ),
              Kanvas(
                latar: const LinearGradient(colors: [Colors.transparent, Colors.transparent]),
                child: Stack(
                  children: [
                    if (!siap)
                      Center(
                        child: _gagal
                            ? Text(widget.teks.gagalDiputar, style: const TextStyle(fontSize: 44))
                            : const SizedBox(
                                width: 70,
                                height: 70,
                                child: CircularProgressIndicator(color: Warna.pelita, strokeWidth: 6),
                              ),
                      ),
                    if (_tampilNama)
                      Align(
                        alignment: Alignment.bottomLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 20),
                          decoration: BoxDecoration(
                            color: const Color(0xCC000000),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            '${_kanal.nomor}   ${_kanal.nama}',
                            style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
