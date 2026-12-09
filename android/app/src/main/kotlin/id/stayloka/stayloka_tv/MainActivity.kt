package id.stayloka.stayloka_tv

import android.content.Context
import android.content.Intent
import android.media.tv.TvContract
import android.media.tv.TvInputInfo
import android.media.tv.TvInputManager
import android.net.Uri
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // TV kamar tidak boleh masuk screensaver selama aplikasi tampil
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private var multicast: WifiManager.MulticastLock? = null
    private var saluran: MethodChannel? = null

    // Tombol Home ditekan saat Stayloka menjadi layar Home: Android mengirimnya ke aplikasi yang sudah jalan
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.hasCategory(Intent.CATEGORY_HOME)) saluran?.invokeMethod("tombolHome", null)
    }

    // Tanpa kunci ini banyak perangkat membuang paket multicast yang datang lewat Wi-Fi
    override fun onResume() {
        super.onResume()
        val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
        multicast = wifi?.createMulticastLock("stayloka")?.apply { acquire() }
    }

    override fun onPause() {
        multicast?.takeIf { it.isHeld }?.release()
        super.onPause()
    }

    private fun mulai(intent: Intent): Boolean = try {
        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (e: Exception) {
        false
    }

    private fun bolehOtomatis(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q || Settings.canDrawOverlays(this)

    private fun bukaAplikasi(paket: String): Boolean {
        val intent = packageManager.getLeanbackLaunchIntentForPackage(paket)
            ?: packageManager.getLaunchIntentForPackage(paket)
        return intent != null && mulai(intent)
    }

    private fun bukaHdmi(nomor: Int): Boolean {
        val tv = getSystemService(Context.TV_INPUT_SERVICE) as? TvInputManager ?: return false
        val hdmi = tv.tvInputList
            .filter { it.isPassthroughInput && it.type == TvInputInfo.TYPE_HDMI }
            .sortedBy { it.id }
        // Utamakan label bawaan TV ("HDMI 2"); bila tidak ada, urutan input
        val input = hdmi.firstOrNull { it.loadLabel(this).toString().replace(" ", "").equals("HDMI$nomor", true) }
            ?: hdmi.getOrNull(nomor - 1)
            ?: return false
        return mulai(Intent(Intent.ACTION_VIEW, TvContract.buildChannelUriForPassthroughInput(input.id)))
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        saluran = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "stayloka/perangkat")
        saluran!!.setMethodCallHandler { call, result ->
                when (call.method) {
                    "model" -> result.success("${Build.MANUFACTURER} ${Build.MODEL}")
                    "folder" -> result.success(filesDir.absolutePath)
                    "bolehOtomatis" -> result.success(bolehOtomatis())
                    // Layar izin Android; false bila TV tidak menyediakannya
                    "mintaOtomatis" -> result.success(
                        mulai(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:$packageName"))),
                    )
                    // Jalan keluar teknisi bila Stayloka menjadi layar Home
                    "bukaSetelanTv" -> result.success(mulai(Intent(Settings.ACTION_SETTINGS)))
                    "bukaAplikasi" -> result.success(bukaAplikasi(call.arguments as String))
                    "bukaHdmi" -> result.success(bukaHdmi(call.arguments as Int))
                    // Membuka aplikasi siaran TV bawaan; nomor kanal dipilih di sana
                    "bukaTuner" -> result.success(mulai(Intent(Intent.ACTION_VIEW, TvContract.Channels.CONTENT_URI)))
                    else -> result.notImplemented()
                }
            }
    }
}
