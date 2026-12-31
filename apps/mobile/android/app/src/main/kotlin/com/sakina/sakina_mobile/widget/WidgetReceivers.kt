package com.sakina.sakina_mobile.widget

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** The alarm firing: a prayer started, or the date turned over. */
class WidgetRefreshReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        WidgetHost.refresh(context)
    }

    companion object {
        const val ACTION_REFRESH = "com.sakina.sakina_mobile.widget.REFRESH"
    }
}

/**
 * The phone rebooted, the app was updated, or the clock/timezone changed.
 *
 * After a reboot every alarm is gone, so the widget has to arm its own again
 * or it would freeze on the last prayer it drew. None of these read or send
 * anything: each one redraws from the record already on the device.
 */
class WidgetBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED,
            -> WidgetHost.refresh(context)
        }
    }
}
