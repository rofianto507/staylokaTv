import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'src/aplikasi.dart';
import 'src/pengendali.dart';
import 'src/penyimpanan.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  var model = 'Android TV';
  try {
    model = await const MethodChannel('stayloka/perangkat').invokeMethod<String>('model') ?? model;
  } on PlatformException {
    // Nama model hanya keterangan di CMS
  } on MissingPluginException {
    // idem
  }

  final pengendali = Pengendali(simpanan: PenyimpananPerangkat(), model: model);
  runApp(AplikasiStayloka(pengendali: pengendali));
  await pengendali.mulai();
}
