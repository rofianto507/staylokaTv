/// Teks yang dibaca tamu. Bahasanya: pilihan tamu di TV, atau "Bahasa Tamu" saat check-in, atau
/// "Bahasa Tampilan" di CMS. Layar untuk teknisi (setelan, kode pasang, PIN, galat sambungan) tetap
/// berbahasa Indonesia. Isi yang diketik admin properti memakai versi Inggrisnya bila diisi.
library;

const salamBawaan = 'Selamat datang, {nama_tamu}';

class Teks {
  const Teks._({required this.inggris});

  static const indonesia = Teks._(inggris: false);
  static const english = Teks._(inggris: true);

  factory Teks.dari(Object? kode) => kode == 'en' ? english : indonesia;

  final bool inggris;

  String _p(String id, String en) => inggris ? en : id;

  String get informasiHotel => _p('Informasi Hotel', 'Hotel Information');
  String get kanalTv => _p('Kanal TV', 'TV Channels');
  String kamar(String nomor) => _p('Kamar $nomor', 'Room $nomor');
  String jumlahInformasi(int n) => _p('$n informasi', n == 1 ? '1 item' : '$n items');
  String get mulai => _p('Mulai', 'Start');
  String get pesanResepsionis => _p('Pesan dari Resepsionis', 'Message from the Front Desk');
  String get ok => 'OK';
  String get pindaiQr => _p('Pindai dengan ponsel Anda', 'Scan with your phone');

  // Layanan kamar
  String get layananKamar => _p('Layanan Kamar', 'Guest Services');
  String get tekanLagi => _p('Tekan OK sekali lagi untuk mengirim', 'Press OK again to send');
  String get mengirim => _p('Mengirim…', 'Sending…');
  String get terkirim => _p('Terkirim', 'Sent');
  String get diproses => _p('Sedang diproses', 'In progress');
  String get selesai => _p('Selesai', 'Done');
  String get tidakTerkirim =>
      _p('Permintaan tidak terkirim. Silakan hubungi resepsionis.', 'Request not sent. Please contact the front desk.');
  String get kirim => _p('kirim', 'send');

  // Petunjuk tombol remote
  String get pilih => _p('pilih', 'select');
  String get buka => _p('buka', 'open');
  String get baca => _p('baca', 'read');
  String get kembali => _p('Kembali', 'Back');
  String get keBeranda => _p('ke Beranda', 'to Home');
  String get keDaftar => _p('ke daftar', 'to list');
  String get sebelumSesudah => _p('sebelum / sesudah', 'previous / next');
  String get gulir => _p('gulir', 'scroll');

  // Kanal yang tidak bisa dibuka
  String belumTerpasang(String nama) => _p('$nama belum terpasang di TV ini.', '$nama is not installed on this TV.');
  String hdmiTidakAda(String nomor) =>
      _p('HDMI $nomor tidak tersedia di TV ini.', 'HDMI $nomor is not available on this TV.');
  String get siaranTidakAda => _p('Siaran TV tidak tersedia di TV ini.', 'Live TV is not available on this TV.');
  String tidakBisaDibuka(String nama) => _p('$nama tidak bisa dibuka di TV ini.', '$nama cannot be opened on this TV.');
  String get gagalDiputar => _p('Siaran tidak bisa diputar.', 'This channel cannot be played.');

  String get layananTidakTersedia => _p('Layanan TV sedang tidak tersedia', 'TV service is currently unavailable');
  String get hubungiResepsionis =>
      _p('Silakan hubungi resepsionis untuk bantuan.', 'Please contact the front desk for assistance.');

  /// Salam bawaan ikut diterjemahkan; salam yang diketik admin tidak diubah.
  String salam(String isian) => isian == salamBawaan ? _p(salamBawaan, 'Welcome, {nama_tamu}') : isian;

  String jam(DateTime w) {
    String dua(int n) => n.toString().padLeft(2, '0');
    return '${dua(w.hour)}${inggris ? ':' : '.'}${dua(w.minute)}';
  }

  String tanggal(DateTime w) {
    final hari = inggris
        ? const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday']
        : const ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
    final bulan = inggris
        ? const [
            'January', 'February', 'March', 'April', 'May', 'June', //
            'July', 'August', 'September', 'October', 'November', 'December',
          ]
        : const [
            'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', //
            'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
          ];
    return '${hari[w.weekday - 1]}, ${w.day} ${bulan[w.month - 1]}';
  }
}
