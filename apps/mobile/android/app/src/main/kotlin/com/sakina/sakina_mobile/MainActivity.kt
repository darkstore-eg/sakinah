package com.sakina.sakina_mobile

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the one platform call this app needs: hand an HTTPS link to the
 * system, so the update screen can open the APK download in the browser.
 *
 * There is no plugin for this on purpose. The app opens exactly one kind of
 * link, the check is HTTPS-only on both sides, and a channel keeps the
 * dependency list (and pubspec.lock) honest.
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
    }

    private companion object {
        const val CHANNEL = "com.sakina.sakina_mobile/open_url"
    }
}
