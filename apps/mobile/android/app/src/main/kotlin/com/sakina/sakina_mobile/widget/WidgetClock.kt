package com.sakina.sakina_mobile.widget

import java.util.Calendar
import java.util.Locale

/** The prayer the widget is counting down to. */
internal data class NextPrayer(
    val key: String,
    val clock: String,
    val minutesOfDay: Int,
    /** True when it is tomorrow's Fajr (the night after Isha). */
    val tomorrow: Boolean,
)

/**
 * Calendar arithmetic for the widget: which day is today, which prayer is
 * next, and when the widget next has something new to say.
 *
 * The times come from the app, computed for the chosen city. Comparing them to
 * "now" uses the phone's own clock, exactly like the app's home screen does,
 * so a phone set to another timezone behaves the same in both places.
 */
internal object WidgetClock {
    fun iso(calendar: Calendar): String = String.format(
        Locale.US,
        "%04d-%02d-%02d",
        calendar.get(Calendar.YEAR),
        calendar.get(Calendar.MONTH) + 1,
        calendar.get(Calendar.DAY_OF_MONTH),
    )

    fun minutesOfDay(calendar: Calendar): Int =
        calendar.get(Calendar.HOUR_OF_DAY) * 60 + calendar.get(Calendar.MINUTE)

    fun tomorrowIso(calendar: Calendar): String {
        val next = calendar.clone() as Calendar
        next.add(Calendar.DAY_OF_MONTH, 1)
        return iso(next)
    }

    /** The next prayer after [calendar], or null when the record does not
     *  reach that far. Null means "do not guess", never "guess Fajr". */
    fun nextPrayer(payload: WidgetPayload, calendar: Calendar): NextPrayer? {
        val today = payload.day(iso(calendar))
        if (today != null) {
            val now = minutesOfDay(calendar)
            for (key in WIDGET_PRAYERS) {
                val at = today.minutes[key] ?: continue
                if (at > now) {
                    return NextPrayer(key, today.clocks[key].orEmpty(), at, tomorrow = false)
                }
            }
        }
        val tomorrow = payload.day(tomorrowIso(calendar)) ?: return null
        val fajr = tomorrow.minutes["fajr"] ?: return null
        return NextPrayer("fajr", tomorrow.clocks["fajr"].orEmpty(), fajr, tomorrow = true)
    }

    /**
     * Milliseconds from now until [next] is due.
     *
     * Minute arithmetic inside one day is safe here: Egypt moves its clocks at
     * midnight, never in the middle of a day, so no prayer crosses a jump.
     */
    fun millisUntil(next: NextPrayer, calendar: Calendar): Long {
        val target = next.minutesOfDay + if (next.tomorrow) MINUTES_PER_DAY else 0
        val remaining = (target - minutesOfDay(calendar)) * 60_000L -
            calendar.get(Calendar.SECOND) * 1000L -
            calendar.get(Calendar.MILLISECOND)
        return if (remaining < 0L) 0L else remaining
    }

    /** The next local midnight, in epoch milliseconds. */
    fun nextMidnightMillis(calendar: Calendar): Long {
        val next = calendar.clone() as Calendar
        next.add(Calendar.DAY_OF_MONTH, 1)
        next.set(Calendar.HOUR_OF_DAY, 0)
        next.set(Calendar.MINUTE, 0)
        next.set(Calendar.SECOND, 0)
        next.set(Calendar.MILLISECOND, 0)
        return next.timeInMillis
    }

    /**
     * When the widget next has something new to show: the next prayer, or
     * midnight (a new day, a new Hijri date, a new ayah), whichever is first.
     */
    fun nextRefreshAt(payload: WidgetPayload, calendar: Calendar): Long {
        val midnight = nextMidnightMillis(calendar)
        val next = nextPrayer(payload, calendar) ?: return midnight
        return minOf(calendar.timeInMillis + millisUntil(next, calendar), midnight)
    }

    private const val MINUTES_PER_DAY = 24 * 60
}
