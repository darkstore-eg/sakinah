package com.sakina.sakina_mobile.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import com.sakina.sakina_mobile.MainActivity
import com.sakina.sakina_mobile.R
import java.util.Calendar

/** What one widget instance shows, worked out once from the stored record. */
private class Content(
    val city: String,
    val hijri: String,
    val clocks: Map<String, String>,
    val next: NextPrayer?,
    val remainingMillis: Long?,
    val ayahText: String,
    val ayahRef: String,
    /** Set when there is nothing fresh to show; replaces the times. */
    val hint: String?,
)

/**
 * Draws the widget. RemoteViews only: no activity, no service, no view code
 * of our own, because the launcher draws this and the app is not running.
 *
 * The countdown is a Chronometer in count-down mode. It ticks by itself, so
 * "باقي ٢:١٤:٠٥" stays true without waking the phone once a minute, and the
 * alarm only has to fire when the prayer actually changes.
 */
internal object WidgetRenderer {

    fun update(context: Context, appWidgetId: Int, size: WidgetSize) {
        val payload = WidgetStore.load(context)
        val content = content(context, payload, Calendar.getInstance())
        val views = RemoteViews(context.packageName, size.layoutId)
        when (size) {
            WidgetSize.SMALL -> bindSmall(context, views, content)
            WidgetSize.WIDE -> bindWide(context, views, content)
            WidgetSize.TALL -> bindTall(context, views, content)
        }
        views.setOnClickPendingIntent(R.id.widget_root, launchIntent(context))
        AppWidgetManager.getInstance(context).updateAppWidget(appWidgetId, views)
    }

    // ---- what to show ----------------------------------------------------

    private fun content(context: Context, payload: WidgetPayload?, now: Calendar): Content {
        if (payload == null) {
            return Content(
                city = "",
                hijri = "",
                clocks = emptyMap(),
                next = null,
                remainingMillis = null,
                ayahText = "",
                ayahRef = "",
                hint = context.getString(R.string.widget_empty),
            )
        }
        val today = payload.day(WidgetClock.iso(now))
        val next = WidgetClock.nextPrayer(payload, now)
        val remaining = next?.let { WidgetClock.millisUntil(it, now) }
        if (today == null) {
            // The record has run out: the app has not been opened for weeks.
            // Showing the last day it knows as if it were today would be a
            // wrong prayer time on someone's home screen.
            return Content(
                city = payload.city,
                hijri = "",
                clocks = emptyMap(),
                next = null,
                remainingMillis = null,
                ayahText = "",
                ayahRef = "",
                hint = context.getString(R.string.widget_stale),
            )
        }
        return Content(
            city = payload.city,
            hijri = today.hijri,
            clocks = today.clocks,
            next = next,
            remainingMillis = remaining,
            ayahText = today.ayahText,
            ayahRef = today.ayahRef,
            hint = null,
        )
    }

    // ---- 2x2: the next prayer -------------------------------------------

    private fun bindSmall(context: Context, views: RemoteViews, content: Content) {
        val next = content.next
        val fresh = content.hint == null && next != null
        views.setTextViewText(R.id.widget_next_label, context.getString(R.string.widget_next_label))
        if (fresh && next != null) {
            val name = prayerName(context, next.key)
            views.setTextViewText(
                R.id.widget_next_name,
                if (next.tomorrow) context.getString(R.string.widget_tomorrow_name, name) else name,
            )
            views.setTextViewText(R.id.widget_next_time, next.clock)
            views.setViewVisibility(R.id.widget_hint, View.GONE)
            bindCountdown(views, content)
        } else {
            views.setTextViewText(R.id.widget_next_name, content.city.ifEmpty { kAppName(context) })
            views.setTextViewText(R.id.widget_next_time, "")
            views.setViewVisibility(R.id.widget_countdown_row, View.GONE)
            views.setViewVisibility(R.id.widget_hint, View.VISIBLE)
            views.setTextViewText(R.id.widget_hint, content.hint ?: context.getString(R.string.widget_empty))
        }
    }

    // ---- 4x2: the day's five times --------------------------------------

    private fun bindWide(context: Context, views: RemoteViews, content: Content) {
        bindHeader(context, views, content)
        bindPrayerCells(context, views, content)
        bindFooter(context, views, content)
    }

    // ---- 4x4: the five times, the ayah, the countdown -------------------

    private fun bindTall(context: Context, views: RemoteViews, content: Content) {
        bindHeader(context, views, content)
        bindPrayerCells(context, views, content)
        val hasAyah = content.ayahText.isNotEmpty()
        views.setViewVisibility(R.id.widget_ayah_block, if (hasAyah) View.VISIBLE else View.GONE)
        if (hasAyah) {
            views.setTextViewText(R.id.widget_ayah_text, content.ayahText)
            views.setTextViewText(R.id.widget_ayah_ref, content.ayahRef)
        }
        bindFooter(context, views, content)
    }

    private fun bindHeader(context: Context, views: RemoteViews, content: Content) {
        views.setTextViewText(R.id.widget_city, content.city.ifEmpty { kAppName(context) })
        views.setTextViewText(R.id.widget_hijri, content.hijri)
        views.setViewVisibility(
            R.id.widget_hijri,
            if (content.hijri.isEmpty()) View.GONE else View.VISIBLE,
        )
    }

    /** The five cells, with the next prayer marked: gold text on a gold wash. */
    private fun bindPrayerCells(context: Context, views: RemoteViews, content: Content) {
        val nextKey = if (content.hint == null) content.next?.key else null
        for (key in WIDGET_PRAYERS) {
            val ids = cellIds(key)
            val isNext = key == nextKey
            views.setTextViewText(ids.name, prayerName(context, key))
            views.setTextViewText(ids.time, content.clocks[key] ?: "—")
            views.setInt(
                ids.cell,
                "setBackgroundResource",
                if (isNext) R.drawable.widget_pill else R.drawable.widget_pill_clear,
            )
            views.setTextColor(
                ids.name,
                context.getColor(if (isNext) R.color.widget_accent else R.color.widget_muted),
            )
            views.setTextColor(
                ids.time,
                context.getColor(if (isNext) R.color.widget_accent else R.color.widget_ink),
            )
        }
    }

    private fun bindFooter(context: Context, views: RemoteViews, content: Content) {
        if (content.hint == null && content.next != null) {
            views.setViewVisibility(R.id.widget_hint, View.GONE)
            bindCountdown(views, content)
        } else {
            views.setViewVisibility(R.id.widget_countdown_row, View.GONE)
            views.setViewVisibility(R.id.widget_hint, View.VISIBLE)
            views.setTextViewText(R.id.widget_hint, content.hint ?: context.getString(R.string.widget_empty))
        }
    }

    private fun bindCountdown(views: RemoteViews, content: Content) {
        val remaining = content.remainingMillis ?: return
        views.setViewVisibility(R.id.widget_countdown_row, View.VISIBLE)
        views.setTextViewText(R.id.widget_countdown_label, null)
        views.setChronometer(
            R.id.widget_countdown,
            SystemClock.elapsedRealtime() + remaining,
            null,
            true,
        )
        views.setChronometerCountDown(R.id.widget_countdown, true)
    }

    // ---- small helpers ---------------------------------------------------

    private class CellIds(val cell: Int, val name: Int, val time: Int)

    private fun cellIds(key: String): CellIds = when (key) {
        "fajr" -> CellIds(R.id.widget_cell_fajr, R.id.widget_fajr_name, R.id.widget_fajr_time)
        "dhuhr" -> CellIds(R.id.widget_cell_dhuhr, R.id.widget_dhuhr_name, R.id.widget_dhuhr_time)
        "asr" -> CellIds(R.id.widget_cell_asr, R.id.widget_asr_name, R.id.widget_asr_time)
        "maghrib" ->
            CellIds(R.id.widget_cell_maghrib, R.id.widget_maghrib_name, R.id.widget_maghrib_time)
        else -> CellIds(R.id.widget_cell_isha, R.id.widget_isha_name, R.id.widget_isha_time)
    }

    private fun prayerName(context: Context, key: String): String = context.getString(
        when (key) {
            "fajr" -> R.string.widget_prayer_fajr
            "dhuhr" -> R.string.widget_prayer_dhuhr
            "asr" -> R.string.widget_prayer_asr
            "maghrib" -> R.string.widget_prayer_maghrib
            else -> R.string.widget_prayer_isha
        },
    )

    private fun kAppName(context: Context): String = context.getString(R.string.app_widget_name)

    /** A tap anywhere opens the app, the same way its icon does. */
    private fun launchIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
            putExtra(WidgetHost.EXTRA_OPEN_HOME, true)
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
}
