import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'konfigurasi.dart';

/// Simpanan konfigurasi dan gambar di folder pribadi aplikasi, supaya TV tetap tampil tanpa jaringan.
class Gudang {
  Gudang(this.folder);

  final Directory folder;

  File get _berkasKonfigurasi => File('${folder.path}/konfigurasi.json');

  File berkas(String sha1) => File('${folder.path}/media/$sha1');

  Future<({int versi, Konfigurasi konfigurasi})?> bacaKonfigurasi() async {
    try {
      final j = jsonDecode(await _berkasKonfigurasi.readAsString()) as Map;
      return (
        versi: j['versi'] as int,
        konfigurasi: Konfigurasi.dariJson((j['konfigurasi'] as Map).cast<String, dynamic>()),
      );
    } on Object {
      return null; // belum ada, atau rusak: diambil ulang dari server
    }
  }

  Future<void> simpanKonfigurasi(int versi, Map<String, dynamic> konfigurasi) =>
      _tulis(_berkasKonfigurasi, utf8.encode(jsonEncode({'versi': versi, 'konfigurasi': konfigurasi})));

  /// Menyimpan hanya bila isinya cocok dengan sidiknya.
  Future<bool> simpanMedia(String sidik, List<int> isi) async {
    if (sha1.convert(isi).toString() != sidik) return false;
    await _tulis(berkas(sidik), isi);
    return true;
  }

  Future<void> buangMediaSelain(Set<String> dipakai) async {
    final media = Directory('${folder.path}/media');
    if (!await media.exists()) return;
    await for (final f in media.list()) {
      if (f is File && !dipakai.contains(f.uri.pathSegments.last)) await f.delete();
    }
  }

  /// TV dilepas atau pindah server: tidak boleh ada sisa data properti lama.
  Future<void> kosongkan() async {
    if (await folder.exists()) await folder.delete(recursive: true);
  }

  // Tulis ke berkas sementara dulu, supaya listrik padam tidak menyisakan berkas separuh
  Future<void> _tulis(File tujuan, List<int> isi) async {
    await tujuan.parent.create(recursive: true);
    final sementara = File('${tujuan.path}.tmp');
    await sementara.writeAsBytes(isi, flush: true);
    await sementara.rename(tujuan.path);
  }
}
