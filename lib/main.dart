import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/aplikasi.dart';
import 'src/gudang.dart';
import 'src/pengendali.dart';
import 'src/penyimpanan.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  const perangkat = MethodChannel('stayloka/perangkat');
  var model = 'Android TV';
  var folder = Directory.systemTemp.path;
  try {
    model = await perangkat.invokeMethod<String>('model') ?? model;
    folder = await perangkat.invokeMethod<String>('folder') ?? folder;
  } on PlatformException {
    // Nama model hanya keterangan di CMS; folder sementara cukup sebagai cadangan
  } on MissingPluginException {
    // idem
  }

  final pengendali = Pengendali(
    simpanan: PenyimpananPerangkat(),
    gudang: Gudang(Directory('$folder/konten')),
    model: model,
    layarAktif: () {
      final keadaan = WidgetsBinding.instance.lifecycleState;
      return keadaan == null || keadaan == AppLifecycleState.resumed;
    },
  );
  runApp(AplikasiStayloka(pengendali: pengendali));
  await pengendali.mulai();
}
