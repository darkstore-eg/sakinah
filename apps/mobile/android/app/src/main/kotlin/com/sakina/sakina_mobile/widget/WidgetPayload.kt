package com.sakina.sakina_mobile.widget

import org.json.JSONObject

/**
 * The record the Flutter side hands over, and nothing else.
 *
 * The app computes the times (on the device, from the chosen city and method)
 * and writes them here; the widget never calculates a prayer time itself, so
 * the two can never disagree. This file only reads what it is given and says
 * "no" to anything it does not recognise.
 */
internal val WIDGET_PRAYERS = listOf("fajr", "dhuhr", "asr", "maghrib", "isha")

/** One calendar day: the five times, how to print them, and the day's ayah. */
internal data class WidgetDay(
    /** `2026-12-31` — the key a day is looked up by. */
    val iso: String,
    /** The Hijri date as the app prints it, digits already formatted. */
    val hijri: String,
    /** Minutes after local midnight, per prayer. */
    val minutes: Map<String, Int>,
    /** The same times as the app prints them (12/24-hour, digit setting). */
    val clocks: Map<String, String>,
    val ayahRef: String,
    val ayahText: String,
)

/** Everything the widget can show, for the days the app prepared. */
internal data class WidgetPayload(
    val city: String,
    val days: List<WidgetDay>,
    val generatedAtMillis: Long,
) {
    private val byDate: Map<String, WidgetDay> by lazy { days.associateBy { it.iso } }

    fun day(iso: String): WidgetDay? = byDate[iso]
}

/** Reads the JSON the app writes. A record it cannot read is no record. */
internal object WidgetPayloadCodec {
    private const val VERSION = 1

    fun parse(raw: String?): WidgetPayload? {
        if (raw.isNullOrBlank()) return null
        return try {
            val root = JSONObject(raw)
            if (root.optInt("v", 0) != VERSION) return null
            val daysJson = root.optJSONArray("days") ?: return null
            val days = ArrayList<WidgetDay>(daysJson.length())
            for (index in 0 until daysJson.length()) {
                val day = daysJson.optJSONObject(index) ?: continue
                val iso = day.optString("d")
                if (iso.isEmpty()) continue
                val minutesJson = day.optJSONObject("m")
                val clocksJson = day.optJSONObject("c")
                val minutes = HashMap<String, Int>(WIDGET_PRAYERS.size)
                val clocks = HashMap<String, String>(WIDGET_PRAYERS.size)
                for (key in WIDGET_PRAYERS) {
                    if (minutesJson == null || !minutesJson.has(key)) continue
                    minutes[key] = minutesJson.optInt(key)
                    clocks[key] = clocksJson?.optString(key).orEmpty()
                }
                // A day without times is a day the widget cannot show: drop it
                // rather than draw an empty row.
                if (minutes.isEmpty()) continue
                days.add(
                    WidgetDay(
                        iso = iso,
                        hijri = day.optString("h"),
                        minutes = minutes,
                        clocks = clocks,
                        ayahRef = day.optString("ar"),
                        ayahText = day.optString("at"),
                    ),
                )
            }
            if (days.isEmpty()) return null
            WidgetPayload(
                city = root.optString("city"),
                days = days,
                generatedAtMillis = root.optLong("at"),
            )
        } catch (e: Exception) {
            null
        }
    }
}
