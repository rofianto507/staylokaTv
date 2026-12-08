// Uji terhadap Odoo sungguhan. Dilewati kecuali STAYLOKA_UJI_SERVER diisi, mis.:
//   STAYLOKA_UJI_SERVER=http://127.0.0.1:8069 flutter test test/ujung_ke_ujung_test.dart
// Selama menunggu, masukkan kode yang tercetak lewat Pasang TV, lalu Lepas TV.
// Jangan diarahkan ke server produksi.
@Timeout(Duration(minutes: 6))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stayloka_tv/src/gudang.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

void main() {
  final server = Platform.environment['STAYLOKA_UJI_SERVER'];

  test('daftar, dipasang, dilepas, daftar ulang', skip: server == null ? 'STAYLOKA_UJI_SERVER kosong' : null, () async {
    final simpanan = SimpananMemori()..setelan = Setelan(server!, 'stayloka');
    final gudang = Gudang(Directory.systemTemp.createTempSync('stayloka_e2e'));
    addTearDown(gudang.kosongkan);
    final p = Pengendali(simpanan: simpanan, gudang: gudang, model: 'Uji ujung ke ujung');
    addTearDown(p.dispose);

    Future<void> tunggu(bool Function() sampai) async {
      for (var i = 0; i < 150 && !sampai(); i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        await p.putaran();
      }
      expect(sampai(), isTrue, reason: 'layar ${p.layar} ${p.pesan ?? ''}');
    }

    await p.mulai();
    expect(p.layar, Layar.kode, reason: p.pesan);
    final tokenPertama = simpanan.token;
    // ignore: avoid_print
    print('KODE=${p.kode}');
    await tunggu(() => p.layar == Layar.terpasang);
    // ignore: avoid_print
    print('TERPASANG=${p.status!.namaProperti}|${p.status!.nomorKamar}');
    if (p.status!.versiTerbit > 0) {
      await tunggu(() => p.konfigurasi != null);
      final k = p.konfigurasi!;
      final terunduh = k.media.where((s) => gudang.berkas(s).existsSync()).length;
      // ignore: avoid_print
      print(
        'KONTEN=v${p.versiKonten} kanal=${k.kanal.length} kategori=${k.kategori.length} '
        'media=$terunduh/${k.media.length}',
      );
      expect(terunduh, k.media.length);
    }
    await tunggu(() => p.layar == Layar.kode);
    expect(simpanan.token, isNot(tokenPertama));
    // ignore: avoid_print
    print('DAFTAR_ULANG_OK');
  });
}
