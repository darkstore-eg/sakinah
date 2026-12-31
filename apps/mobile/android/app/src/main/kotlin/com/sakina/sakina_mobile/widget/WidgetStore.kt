package com.sakina.sakina_mobile.widget

import android.content.Context

/**
 * Where the record lives between app launches.
 *
 * The app's own preferences are Flutter's; this one belongs to the widget and
 * is written by the app through [WidgetHost]. Keeping it separate means the
 * widget never has to parse Flutter's settings format, and the record survives
 * as long as the app is installed.
 */
internal object WidgetStore {
    private const val PREFS = "sakina_home_widget"
    private const val KEY_PAYLOAD = "payload"

    fun load(context: Context): WidgetPayload? =
        WidgetPayloadCodec.parse(prefs(context).getString(KEY_PAYLOAD, null))

    /** Stores [raw] and returns what the widget will draw, or null when the
     *  record was unreadable (the previous one is kept). */
    fun save(context: Context, raw: String?): WidgetPayload? {
        val payload = WidgetPayloadCodec.parse(raw) ?: return null
        prefs(context).edit().putString(KEY_PAYLOAD, raw).apply()
        return payload
    }

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
