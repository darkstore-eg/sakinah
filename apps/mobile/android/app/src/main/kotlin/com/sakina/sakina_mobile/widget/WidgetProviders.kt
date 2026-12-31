package com.sakina.sakina_mobile.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle
import com.sakina.sakina_mobile.R

/** The three sizes the app offers, and the layout each one draws. */
enum class WidgetSize(val layoutId: Int) {
    /** 2x2: the next prayer, its time, and how long is left. */
    SMALL(R.layout.widget_sakina_small),

    /** 4x2: today's five times, the next one marked, and the Hijri date. */
    WIDE(R.layout.widget_sakina_wide),

    /** 4x4: the five times, the Hijri date, آية اليوم, and the countdown. */
    TALL(R.layout.widget_sakina_tall),
}

/**
 * What the launcher calls: every entry point ends in one place, [WidgetHost],
 * which redraws every instance from the stored record and arms the next
 * refresh.
 *
 * Nothing here starts a service or holds a wake lock: a widget update is a few
 * milliseconds of drawing.
 */
abstract class SakinaWidgetProvider : AppWidgetProvider() {
    internal abstract val size: WidgetSize

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        WidgetHost.refresh(context)
    }

    override fun onEnabled(context: Context) {
        // The first instance was placed: draw it now instead of waiting for
        // the launcher's next update pass.
        WidgetHost.refresh(context)
    }

    override fun onDisabled(context: Context) {
        // The last instance is gone: stop the alarms. The record stays, so
        // putting the widget back shows the right times immediately.
        WidgetHost.cancelIfUnused(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        WidgetHost.refresh(context)
    }
}

class SakinaSmallWidgetProvider : SakinaWidgetProvider() {
    override val size: WidgetSize = WidgetSize.SMALL
}

class SakinaWideWidgetProvider : SakinaWidgetProvider() {
    override val size: WidgetSize = WidgetSize.WIDE
}

class SakinaTallWidgetProvider : SakinaWidgetProvider() {
    override val size: WidgetSize = WidgetSize.TALL
}
