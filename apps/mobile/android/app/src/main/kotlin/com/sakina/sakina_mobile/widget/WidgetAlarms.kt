package com.sakina.sakina_mobile.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/**
 * One alarm, for the moment the widget next has something new to say.
 *
 * It is an `RTC` alarm, not `RTC_WAKEUP`: a home screen has nothing to tell
 * anyone at 4am, so a phone that is asleep when the prayer arrives gets the
 * redraw when it wakes up. That is also why there is no per-minute tick and no
 * service: the countdown is a Chronometer, which ticks by itself while it is on
 * screen.
 */
internal object WidgetAlarms {
    private const val REQUEST = 7301

    /** How late an inexact alarm may be when exact alarms are not allowed. */
    private const val WINDOW_MILLIS = 10 * 60 * 1000L

    fun arm(context: Context, payload: WidgetPayload) {
        val at = WidgetClock.nextRefreshAt(payload, Calendar.getInstance())
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = pendingIntent(context)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                !manager.canScheduleExactAlarms()
            ) {
                // The person has not allowed exact alarms (Android 12+). A
                // prayer time ten minutes late is better than none, and the
                // app tells them where to turn it on.
                manager.setWindow(AlarmManager.RTC, at, WINDOW_MILLIS, pending)
            } else {
                manager.setExactAndAllowWhileIdle(AlarmManager.RTC, at, pending)
            }
        } catch (e: SecurityException) {
            manager.setWindow(AlarmManager.RTC, at, WINDOW_MILLIS, pending)
        }
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.cancel(pendingIntent(context))
    }

    private fun pendingIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST,
        Intent(context, WidgetRefreshReceiver::class.java).apply {
            action = WidgetRefreshReceiver.ACTION_REFRESH
        },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
