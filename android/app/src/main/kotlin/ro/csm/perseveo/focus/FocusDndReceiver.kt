package ro.csm.perseveo.focus

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Turns the focus Do Not Disturb off at the session's planned end, without
 * Flutter (the app may have been killed), and re-arms that alarm after a
 * reboot or an app update. See [FocusDnd].
 */
class FocusDndReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_RESTORE,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> FocusDnd(context).onAlarmOrBoot()
        }
    }

    companion object {
        const val ACTION_RESTORE = "ro.csm.perseveo.focus.RESTORE_DND"
    }
}
