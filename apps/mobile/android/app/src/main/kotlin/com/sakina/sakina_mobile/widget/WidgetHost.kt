package com.sakina.sakina_mobile.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context

/**
 * The one entry point for both sides: the app hands over a new record, or the
 * launcher/clock asks for a redraw.
 *
 * Everything that changes what the widget says goes through here, so there is
 * exactly one place that stores a record, redraws the instances and decides
 * when to wake up next.
 */
internal object WidgetHost {
    /** Set on the tap intent so the app can open on its home screen. */
    const val EXTRA_OPEN_HOME = "com.sakina.sakina_mobile.OPEN_HOME"

    private val sizes = listOf(
        SakinaSmallWidgetProvider::class.java to WidgetSize.SMALL,
        SakinaWideWidgetProvider::class.java to WidgetSize.WIDE,
        SakinaTallWidgetProvider::class.java to WidgetSize.TALL,
    )

    /** Stores a record from the app. False when it is not one we can read. */
    fun sync(context: Context, raw: String?): Boolean {
        val payload = WidgetStore.save(context, raw) ?: return false
        redraw(context)
        if (hasWidgets(context)) WidgetAlarms.arm(context, payload) else WidgetAlarms.cancel(context)
        return true
    }

    /** Redraws from what is stored and re-arms the next refresh. */
    fun refresh(context: Context) {
        val payload = WidgetStore.load(context)
        redraw(context)
        if (payload != null && hasWidgets(context)) {
            WidgetAlarms.arm(context, payload)
        } else {
            WidgetAlarms.cancel(context)
        }
    }

    fun redraw(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for ((provider, size) in sizes) {
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            for (id in ids) {
                try {
                    WidgetRenderer.update(context, id, size)
                } catch (e: Exception) {
                    // One broken instance must not stop the others from
                    // drawing; the launcher will ask again on its next pass.
                }
            }
        }
    }

    fun hasWidgets(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        return sizes.any { (provider, _) ->
            manager.getAppWidgetIds(ComponentName(context, provider)).isNotEmpty()
        }
    }

    fun cancelIfUnused(context: Context) {
        if (!hasWidgets(context)) WidgetAlarms.cancel(context)
    }
}
