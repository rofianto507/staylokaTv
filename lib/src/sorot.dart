import 'package:flutter/material.dart';

/// Kartu yang bisa dipilih remote. Fokus ditandai bingkai putih tebal dan sedikit membesar.
class Sorot extends StatefulWidget {
  const Sorot({
    super.key,
    required this.child,
    this.onTap,
    this.onFokus,
    this.node,
    this.awal = false,
    this.sudut = 22,
    this.skala = 1.05,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onFokus;
  final FocusNode? node;

  /// Mendapat fokus saat pertama tampil.
  final bool awal;
  final double sudut;
  final double skala;

  @override
  State<Sorot> createState() => _SorotState();
}

class _SorotState extends State<Sorot> {
  FocusNode? _milikSendiri;
  bool _fokus = false;

  FocusNode get _node => widget.node ?? (_milikSendiri ??= FocusNode());

  @override
  void initState() {
    super.initState();
    if (widget.awal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _node.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _milikSendiri?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sudut = BorderRadius.circular(widget.sudut);
    return AnimatedScale(
      scale: _fokus ? widget.skala : 1,
      duration: const Duration(milliseconds: 120),
      child: InkWell(
        focusNode: _node,
        borderRadius: sudut,
        focusColor: Colors.transparent,
        // Tanpa aksi pun kartu tetap harus bisa difokus
        onTap: widget.onTap ?? () {},
        onFocusChange: (f) {
          setState(() => _fokus = f);
          if (!f) return;
          widget.onFokus?.call();
          Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 200));
        },
        child: Container(
          foregroundDecoration: BoxDecoration(
            borderRadius: sudut,
            border: _fokus
                ? Border.all(color: Colors.white, width: 6, strokeAlign: BorderSide.strokeAlignOutside)
                : null,
          ),
          child: ClipRRect(borderRadius: sudut, child: widget.child),
        ),
      ),
    );
  }
}
