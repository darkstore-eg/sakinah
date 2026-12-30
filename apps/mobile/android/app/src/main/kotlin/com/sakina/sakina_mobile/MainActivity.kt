package com.sakina.sakina_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the two platform calls this app needs.
 *
 * 1. Hand an HTTPS link to the system, so the update screen can open the APK
 *    download in the browser.
 * 2. Open the three system screens an adhan alert depends on: app
 *    notification settings, exact alarms and battery optimisation. No
 *    plugin in this app can open them, and a user on a Xiaomi or an Oppo has
 *    to change exactly those two settings or the alert is killed in the
 *    background.
 *
 * There is no plugin for either on purpose: the app opens exactly one kind
 * of link and three fixed settings screens, the checks are on both sides,
 * and a channel keeps the dependency list (and pubspec.lock) honest.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "open") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val raw = call.argument<String>("url")
                val uri = raw?.let { Uri.parse(it) }
                if (uri == null || uri.scheme != "https") {
                    // The app refuses cleartext links and so does this side.
                    result.error("unsupported", "only https links are opened", null)
                    return@setMethodCallHandler
                }
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, uri))
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.error("no_handler", e.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SETTINGS_CHANNEL)
            .setMethodCallHandler { call, result ->
                val intent = when (call.method) {
                    "notification_settings" -> notificationSettingsIntent()
                    "battery_settings" ->
                        Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                    "full_screen_intent_settings" -> fullScreenIntentSettingsIntent()
                    else -> null
                }
                if (intent == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    startActivity(intent)
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.error("no_handler", e.message, null)
                }
            }
    }

    private fun notificationSettingsIntent(): Intent =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName"),
            )
        }

    private fun fullScreenIntentSettingsIntent(): Intent? =
        if (Build.VERSION.SDK_INT >= 34) {
            Intent(
                "android.settings.MANAGE_APP_USE_FULL_SCREEN_INTENT",
                Uri.parse("package:$packageName"),
            )
        } else {
            null
        }

    private companion object {
        const val CHANNEL = "com.sakina.sakina_mobile/open_url"
        const val SETTINGS_CHANNEL = "com.sakina.sakina_mobile/open_settings"
    }
}
