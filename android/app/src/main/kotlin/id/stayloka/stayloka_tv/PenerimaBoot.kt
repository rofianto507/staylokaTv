package id.stayloka.stayloka_tv

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Membuka Stayloka sesudah TV menyala. Tanpa izin, Android 10+ mengabaikan permintaan ini. */
class PenerimaBoot : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED &&
            intent.action != "android.intent.action.QUICKBOOT_POWERON"
        ) return
        try {
            context.startActivity(Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        } catch (e: Exception) {
            // Perangkat menolak: aplikasi tetap bisa dibuka dari daftar aplikasi
        }
    }
}
