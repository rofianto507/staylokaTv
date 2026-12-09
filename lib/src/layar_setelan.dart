import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'logo.dart';
import 'model.dart';
import 'perangkat.dart';
import 'tema.dart';

class LayarSetelan extends StatefulWidget {
  const LayarSetelan({
    super.key,
    required this.awal,
    required this.simpan,
    this.batal,
    this.video = true,
    this.ubahVideo,
    this.perangkat = const Perangkat(),
  });

  final Perangkat perangkat;

  final Setelan awal;
  final ValueChanged<Setelan> simpan;
  final bool video;
  final ValueChanged<bool>? ubahVideo;

  /// Null saat pertama kali diatur: tidak ada yang bisa dibatalkan.
  final VoidCallback? batal;

  @override
  State<LayarSetelan> createState() => _LayarSetelanState();
}

class _LayarSetelanState extends State<LayarSetelan> {
  late final _server = TextEditingController(text: widget.awal.server);
  late final _database = TextEditingController(text: widget.awal.database.isEmpty ? 'stayloka' : widget.awal.database);
  String? _galat;
  bool _otomatis = false;
  // Izin diubah di layar Android, jadi diperiksa lagi saat kembali ke aplikasi
  late final AppLifecycleListener _kembali;

  @override
  void initState() {
    super.initState();
    _kembali = AppLifecycleListener(onResume: _periksaOtomatis);
    _periksaOtomatis();
  }

  Future<void> _periksaOtomatis() async {
    final boleh = await widget.perangkat.bolehOtomatis();
    if (mounted) setState(() => _otomatis = boleh);
  }

  Future<void> _aturOtomatis() async {
    final terbuka = await widget.perangkat.mintaOtomatis();
    if (mounted) {
      setState(() => _galat = terbuka ? null : 'TV ini tidak menyediakan layar izin. Aktifkan lewat komputer.');
    }
  }

  Future<void> _bukaSetelanTv() async {
    final terbuka = await widget.perangkat.bukaSetelanTv();
    if (mounted) setState(() => _galat = terbuka ? null : 'Setelan TV tidak bisa dibuka.');
  }

  @override
  void dispose() {
    _kembali.dispose();
    _server.dispose();
    _database.dispose();
    super.dispose();
  }

  void _simpan() {
    final hasil = Setelan.periksa(_server.text, _database.text);
    if (hasil.setelan == null) {
      setState(() => _galat = hasil.galat);
    } else {
      widget.simpan(hasil.setelan!);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Scaffold diperlukan TextField; kanvas tetap penuh walau papan ketik muncul
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: PopScope(
        canPop: widget.batal == null,
        onPopInvokedWithResult: (sudah, _) {
          if (!sudah) widget.batal?.call();
        },
        child: Kanvas(
          child: Stack(
            children: [
              const Align(alignment: Alignment.bottomCenter, child: LogoStayloka(ukuran: 34)),
              Align(
                // Di bagian atas supaya tidak tertutup papan ketik layar
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: 1000,
                  // Bisa digulir bila tidak muat; fokus remote ikut menggeser
                  child: SingleChildScrollView(
                    clipBehavior: Clip.none,
                    child: FocusTraversalGroup(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Setelan server', style: TextStyle(fontSize: 56, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 40),
                          _Isian(label: 'Alamat server', isi: _server),
                          // Database hanya ditanyakan untuk server jaringan lokal
                          ListenableBuilder(
                            listenable: _server,
                            builder: (context, _) => Setelan.lokal(_server.text)
                                ? Padding(
                                    padding: const EdgeInsets.only(top: 28),
                                    child: _Isian(label: 'Nama database', isi: _database),
                                  )
                                : const SizedBox.shrink(),
                          ),
                          SizedBox(
                            height: 70,
                            child: Center(
                              child: Text(_galat ?? '', style: const TextStyle(fontSize: 30, color: Warna.sambut)),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TombolTv(label: 'Simpan', onPressed: _simpan, autofocus: true),
                              if (widget.batal != null) ...[
                                const SizedBox(width: 30),
                                TombolTv(label: 'Batal', onPressed: widget.batal!),
                              ],
                            ],
                          ),
                          const SizedBox(height: 28),
                          // Turun ke baris berikutnya bila tidak muat
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 30,
                            runSpacing: 20,
                            children: [
                              // Matikan pada TV yang lemah; gambar latar yang dipakai
                              if (widget.ubahVideo != null)
                                TombolTv(
                                  label: 'Video latar: ${widget.video ? 'Nyala' : 'Mati'}',
                                  onPressed: () => widget.ubahVideo!(!widget.video),
                                ),
                              TombolTv(label: 'Setelan TV', onPressed: _bukaSetelanTv),
                            ],
                          ),
                          const SizedBox(height: 20),
                          TombolTv(label: 'Buka otomatis: ${_otomatis ? 'Nyala' : 'Mati'}', onPressed: _aturOtomatis),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Isian untuk remote. Berpindah dengan panah tidak membuka papan ketik layar, karena papan ketik TV
/// menangkap semua tombol panah dan OK. Papan ketik baru terbuka bila OK ditekan pada isian.
class _Isian extends StatefulWidget {
  const _Isian({required this.label, required this.isi});

  final String label;
  final TextEditingController isi;

  @override
  State<_Isian> createState() => _IsianState();
}

class _IsianState extends State<_Isian> {
  final _kotak = FocusNode();
  final _teks = FocusNode();
  bool _mengetik = false;
  bool _fokus = false;

  @override
  void initState() {
    super.initState();
    _teks.addListener(() {
      if (!_teks.hasFocus && _mengetik && mounted) setState(() => _mengetik = false);
    });
  }

  @override
  void dispose() {
    _kotak.dispose();
    _teks.dispose();
    super.dispose();
  }

  void _mulai() {
    setState(() => _mengetik = true);
    // autofocus diabaikan selama kotak masih memegang fokus, jadi diminta langsung
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _teks.requestFocus();
    });
  }

  void _selesai() {
    setState(() => _mengetik = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _kotak.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    const gaya = TextStyle(fontSize: 36, color: Colors.white);
    return InkWell(
      focusNode: _kotak,
      canRequestFocus: !_mengetik,
      borderRadius: BorderRadius.circular(18),
      onFocusChange: (f) => setState(() => _fokus = f),
      onTap: _mengetik ? null : _mulai,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
        decoration: BoxDecoration(
          color: Warna.kartu,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: _fokus || _mengetik ? Colors.white : Colors.transparent, width: 6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.label, style: const TextStyle(fontSize: 26, color: Warna.redup)),
            const SizedBox(height: 6),
            if (_mengetik)
              CallbackShortcuts(
                // Sesudah papan ketik ditutup, panah keluar dari isian
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.arrowDown): _selesai,
                  const SingleActivator(LogicalKeyboardKey.arrowUp): _selesai,
                },
                child: TextField(
                  controller: widget.isi,
                  focusNode: _teks,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableInteractiveSelection: false,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _selesai(),
                  style: gaya,
                  decoration: const InputDecoration.collapsed(hintText: null),
                ),
              )
            else
              ListenableBuilder(
                listenable: widget.isi,
                builder: (_, _) => Text(widget.isi.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: gaya),
              ),
          ],
        ),
      ),
    );
  }
}
