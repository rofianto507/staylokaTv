import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stayloka_tv/src/aplikasi.dart';
import 'package:stayloka_tv/src/model.dart';
import 'package:stayloka_tv/src/pengendali.dart';

import 'tiruan.dart';

void main() {
  Future<(Pengendali, ServerTiruan, SimpananMemori)> buka(
    WidgetTester tester, {
    bool diatur = true,
    Map<String, dynamic>? status,
    Size ukuran = const Size(960, 540),
  }) async {
    tester.view.physicalSize = ukuran;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = ServerTiruan();
    final simpanan = SimpananMemori();
    if (diatur) simpanan.setelan = Setelan.bawaan;
    if (status != null) {
      simpanan.token = 'tok';
      server.jawab = (r) async => ServerTiruan.baik(status);
    } else {
      server.jawab = (r) async => ServerTiruan.baik({'token': 'tok', 'kode_pasangan': 'K7M2QX'});
    }
    final p = server.pengendali(simpanan);
    await tester.pumpWidget(AplikasiStayloka(pengendali: p));
    await tester.runAsync(p.mulai);
    await tester.pump();
    return (p, server, simpanan);
  }

  // Teks tanpa Material di atasnya tampil bergaris bawah kuning (gaya darurat Flutter)
  void teksBergayaBenar(WidgetTester tester) {
    for (final w in tester.widgetList<RichText>(find.byType(RichText))) {
      expect(w.text.style?.decoration, isNot(TextDecoration.underline), reason: w.text.toPlainText());
    }
  }

  Future<void> tekan(WidgetTester tester, LogicalKeyboardKey k) async {
    await tester.sendKeyEvent(k);
    await tester.pump(const Duration(milliseconds: 200));
  }

  // Layar kecil dan besar: kelebihan isi (overflow) membuat tes gagal
  for (final ukuran in const [Size(960, 540), Size(1280, 720), Size(1920, 1080), Size(1280, 800)]) {
    testWidgets('semua layar muat di ${ukuran.width.toInt()}x${ukuran.height.toInt()}', (tester) async {
      final (p, server, _) = await buka(tester, ukuran: ukuran);
      expect(find.text('K7M2QX'), findsOneWidget);
      teksBergayaBenar(tester);
      p.bukaSetelan();
      await tester.pump();
      expect(find.text('Setelan server'), findsOneWidget);
      for (final (jawab, teks) in [
        (ServerTiruan.baik(ServerTiruan.terpasang()), 'Kamar 101'),
        (ServerTiruan.baik(ServerTiruan.terpasang('berhenti')), 'Layanan TV sedang tidak tersedia'),
      ]) {
        server.jawab = (r) async => jawab;
        await tester.runAsync(p.tutupSetelan);
        await tester.pump();
        expect(find.text(teks), findsOneWidget);
        teksBergayaBenar(tester);
        p.bukaSetelan();
        await tester.pump();
      }
      p.dispose();
    });
  }

  testWidgets('remote: setelan bawaan tersimpan cukup dengan OK', (tester) async {
    final (p, _, simpanan) = await buka(tester, diatur: false);
    expect(find.text('Batal'), findsNothing);
    await tester.pump();
    await tester.runAsync(() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(simpanan.setelan?.server, 'https://stayloka.selstudio.id');
    expect(p.layar, Layar.kode);
    p.dispose();
  });

  testWidgets('remote: panah tidak membuka papan ketik, OK pada isian membukanya', (tester) async {
    final (p, _, simpanan) = await buka(tester, diatur: false);
    await tester.pump();
    expect(find.text('Nama database'), findsNothing, reason: 'server internet');
    await tekan(tester, LogicalKeyboardKey.arrowUp); // isian alamat
    expect(find.byType(TextField), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);

    await tekan(tester, LogicalKeyboardKey.select);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField), '192.168.1.10');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('192.168.1.10'), findsOneWidget);
    expect(find.text('Nama database'), findsOneWidget, reason: 'server lokal');

    await tekan(tester, LogicalKeyboardKey.arrowDown); // database
    await tekan(tester, LogicalKeyboardKey.arrowDown); // Simpan
    await tester.runAsync(() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.select);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(simpanan.setelan?.server, 'https://192.168.1.10');
    p.dispose();
  });

  testWidgets('layar terpasang tanpa tombol; urutan rahasia membuka setelan', (tester) async {
    final (p, _, _) = await buka(tester, status: ServerTiruan.terpasang());
    expect(find.text('Hotel Uji Stayloka'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
    for (final k in urutanSetelan.take(5)) {
      await tekan(tester, k);
    }
    expect(p.layar, Layar.terpasang);
    await tekan(tester, urutanSetelan.last);
    expect(p.layar, Layar.setelan);
    p.dispose();
  });
}
