package com.sakina.sakina_mobile

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import androidx.core.content.FileProvider
import android.provider.OpenableColumns
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import com.sakina.sakina_mobile.widget.WidgetHost

/**
 * Hosts the platform calls this app needs.
 *
 * 1. Open the fixed system screens an adhan alert depends on: app
 *    notification settings, exact alarms and battery optimisation. No
 *    plugin in this app can open them, and a user on a Xiaomi or an Oppo
 *    has to change exactly those two settings or the alert is killed in the
 *    background.
 * 2. Record and import the user's own adhan.
 * 3. Download an update APK into the app's own files and hand it to the
 *    system installer, with progress on an event channel.
 *
 * There is no plugin for any of them on purpose: the app needs one kind of
 * each, the checks are on both sides, and a channel keeps the dependency
 * list (and pubspec.lock) honest.
 */
class MainActivity : FlutterActivity() {
    /**
     * True when this cold start came from a tap on the home-screen widget.
     * Read once by the Dart side (it opens the home screen instead of the tab
     * that was open last), then cleared.
     */
    private var launchedFromWidget = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Read before super: the activity's own intent is still the widget's.
        launchedFromWidget =
            intent?.getBooleanExtra(WidgetHost.EXTRA_OPEN_HOME, false) == true
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_EVENTS)
            .setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                        updateEvents = events
                    }

                    override fun onCancel(arguments: Any?) {
                        updateEvents = null
                    }
                },
            )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canInstall" -> result.success(canInstall())
                    "openInstallPermission" -> {
                        val intent = installPermissionIntent()
                        if (intent == null) {
                            result.success(canInstall())
                        } else {
                            startActivity(intent)
                            result.success(true)
                        }
                    }
                    "download" -> {
                        startDownload(
                            call.argument<String>("url"),
                            call.argument<Int>("expectedBytes") ?: 0,
                        )
                        result.success(true)
                    }
                    // Which APK to fetch: the manifest carries a file per
                    // ABI, and the one for this phone is 40 MiB smaller than
                    // the universal build. Read from the platform because
                    // Dart has no way to ask the device.
                    "abi" -> result.success(
                        android.os.Build.SUPPORTED_ABIS?.firstOrNull() ?: "",
                    )
                    "install" -> result.success(installUpdate())
                    "cancel" -> {
                        cancelDownload()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // The home-screen widget: the app hands over what the widget shows
        // (times, Hijri date, آية اليوم) as one JSON record, and asks whether
        // this launch came from a tap on the widget.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sync" -> result.success(WidgetHost.sync(this, call.arguments as? String))
                    "refresh" -> {
                        WidgetHost.refresh(this)
                        result.success(true)
                    }
                    "consumeWidgetLaunch" -> {
                        val fromWidget = launchedFromWidget
                        launchedFromWidget = false
                        result.success(fromWidget)
                    }
                    else -> result.notImplemented()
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


        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, RECORDER_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "micAllowed" -> result.success(hasMic())
                    "requestMic" -> requestMic(result)
                    "start" -> result.success(startRecording())
                    "stop" -> result.success(stopRecording())
                    "play" -> {
                        play(call.argument<String>("path"))
                        result.success(true)
                    }
                    "stopPlayback" -> {
                        stopPlayback()
                        result.success(true)
                    }
                    "delete" -> {
                        delete(call.argument<String>("path"))
                        result.success(true)
                    }
                    "playRaw" -> {
                        playRaw(call.argument<String>("name"))
                        result.success(true)
                    }
                    "pickAudio" -> pickAudio(result)
                    "appSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName"),
                            ),
                        )
                        result.success(true)
                    }
                    "copyToAdhan" -> result.success(
                        copyToAdhan(call.argument<String>("path")),
                    )
                    else -> result.notImplemented()
                }
            }
    }

    // ---- in-app update ---------------------------------------------------

    private var updateEvents: EventChannel.EventSink? = null
    private var downloadThread: Thread? = null

    @Volatile private var downloadCancelled = false

    /** The APK lands in the app's own files, in the one directory the
     * FileProvider shares for updates. Nothing is written anywhere else. */
    private fun updateFile(): File =
        File(File(filesDir, "updates").apply { mkdirs() }, "sakina-update.apk")

    /** Android 8+ asks the user before an app may install packages. */
    private fun canInstall(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            packageManager.canRequestPackageInstalls()

    private fun installPermissionIntent(): Intent? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName"),
            )
        } else {
            null
        }

    private fun emitUpdate(
        status: String,
        received: Long,
        total: Long,
        message: String?,
    ) {
        val payload = HashMap<String, Any?>()
        payload["status"] = status
        payload["received"] = received
        payload["total"] = if (total > 0) total else null
        payload["message"] = message
        runOnUiThread { updateEvents?.success(payload) }
    }

    /**
     * Downloads on a thread of its own: a 100 MB APK must not block the
     * platform thread or the Flutter isolate, and the file has to be
     * complete before the installer sees it.
     */
    private fun startDownload(rawUrl: String?, expectedBytes: Int) {
        val uri = rawUrl?.let { Uri.parse(it) }
        if (uri == null || uri.scheme != "https") {
            emitUpdate("failed", 0, 0, "رابط التحميل مش https")
            return
        }
        cancelDownload()
        downloadCancelled = false
        val target = updateFile()
        target.delete()
        val thread =
            Thread {
                var connection: HttpURLConnection? = null
                try {
                    connection =
                        (URL(uri.toString()).openConnection() as HttpURLConnection).apply {
                            connectTimeout = 20000
                            readTimeout = 20000
                            instanceFollowRedirects = true
                        }
                    connection.connect()
                    if (connection.responseCode != HttpURLConnection.HTTP_OK) {
                        target.delete()
                        emitUpdate(
                            "failed",
                            0,
                            0,
                            "السيرفر رد " + connection.responseCode,
                        )
                        return@Thread
                    }
                    val total = connection.contentLengthLong
                    var received = 0L
                    var lastEmit = 0L
                    val buffer = ByteArray(64 * 1024)
                    connection.inputStream.use { input ->
                        target.outputStream().use { output ->
                            while (true) {
                                if (downloadCancelled) {
                                    target.delete()
                                    return@Thread
                                }
                                val read = input.read(buffer)
                                if (read <= 0) break
                                output.write(buffer, 0, read)
                                received += read
                                val now = System.currentTimeMillis()
                                if (now - lastEmit > 150) {
                                    lastEmit = now
                                    emitUpdate("running", received, total, null)
                                }
                            }
                        }
                    }
                    if (downloadCancelled) {
                        target.delete()
                        return@Thread
                    }
                    // The manifest publishes the size: a file that ends short
                    // is deleted instead of being offered to the installer.
                    val expected = if (expectedBytes > 0) expectedBytes.toLong() else total
                    if (expected > 0 && target.length() != expected) {
                        target.delete()
                        emitUpdate("failed", 0, 0, "التنزيل مش كامل، جرّب تاني")
                        return@Thread
                    }
                    emitUpdate("done", received, if (total > 0) total else received, null)
                } catch (e: Exception) {
                    target.delete()
                    emitUpdate("failed", 0, 0, "مش قادر أنزّل التحديث دلوقتي")
                } finally {
                    connection?.disconnect()
                }
            }
        downloadThread = thread
        thread.start()
    }

    private fun cancelDownload() {
        downloadCancelled = true
        downloadThread?.interrupt()
        downloadThread = null
        updateFile().delete()
    }

    /** Opens the system installer on the downloaded APK. The user still has
     * to confirm the install; nothing is installed silently. */
    private fun installUpdate(): Boolean {
        if (!canInstall()) return false
        val file = updateFile()
        if (!file.exists()) return false
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent =
                Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: IllegalArgumentException) {
            false
        }
    }

    // ---- the user's own adhan -------------------------------------------

    private var recorder: MediaRecorder? = null
    private var recordingPath: String? = null
    private var player: MediaPlayer? = null
    private var pendingMic: MethodChannel.Result? = null

    private fun hasMic(): Boolean =
        checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestMic(result: MethodChannel.Result) {
        if (hasMic()) {
            result.success(true)
            return
        }
        pendingMic = result
        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), MIC_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != MIC_REQUEST) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingMic?.success(granted)
        pendingMic = null
    }

    /** Writes into the app's own files directory; nothing is uploaded. */
    private fun startRecording(): String? {
        if (!hasMic()) return null
        stopPlayback()
        stopRecording()
        return try {
            val dir = File(filesDir, "adhan").apply { mkdirs() }
            val file = File(dir, "rec_" + System.currentTimeMillis() + ".m4a")
            val next = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(this)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            next.setAudioSource(MediaRecorder.AudioSource.MIC)
            next.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            next.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            next.setAudioEncodingBitRate(64000)
            next.setAudioSamplingRate(44100)
            next.setOutputFile(file.absolutePath)
            next.prepare()
            next.start()
            recorder = next
            recordingPath = file.absolutePath
            file.absolutePath
        } catch (e: Exception) {
            stopRecording()
            null
        }
    }

    private fun stopRecording(): String? {
        val current = recorder ?: return recordingPath
        return try {
            current.stop()
            recordingPath
        } catch (e: Exception) {
            null
        } finally {
            current.release()
            recorder = null
        }
    }

    private fun play(path: String?) {
        if (path == null) return
        stopPlayback()
        player = try {
            MediaPlayer().apply {
                setDataSource(path)
                prepare()
                start()
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun stopPlayback() {
        player?.run {
            try {
                if (isPlaying) stop()
            } catch (e: IllegalStateException) {
                // Already stopped.
            }
            release()
        }
        player = null
    }

    /** Plays a bundled sound from res/raw, for the in-app preview. */
    private fun playRaw(name: String?) {
        if (name == null) return
        stopPlayback()
        val id = resources.getIdentifier(name, "raw", packageName)
        if (id == 0) return
        player = try {
            MediaPlayer.create(this, id).apply { start() }
        } catch (e: Exception) {
            null
        }
    }

    // ---- importing a file from the device -------------------------------

    private var pendingPick: MethodChannel.Result? = null

    private fun pickAudio(result: MethodChannel.Result) {
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "audio/*"
        }
        try {
            startActivityForResult(intent, PICK_AUDIO_REQUEST)
        } catch (e: ActivityNotFoundException) {
            pendingPick = null
            result.error("no_handler", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_AUDIO_REQUEST) return
        val result = pendingPick
        pendingPick = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            result?.success(null)
            return
        }
        val name = displayName(uri) ?: "adhan"
        val target = File(cacheDir, "pick_" + System.currentTimeMillis() + "_" + name)
        try {
            contentResolver.openInputStream(uri)?.use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
            result?.success(
                mapOf(
                    "name" to name,
                    "size" to target.length(),
                    "path" to target.absolutePath,
                ),
            )
        } catch (e: Exception) {
            target.delete()
            result?.error("copy_failed", e.message, null)
        }
    }

    private fun displayName(uri: Uri): String? {
        val cursor: Cursor = contentResolver.query(uri, null, null, null, null)
            ?: return null
        return cursor.use {
            val index = it.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (index >= 0 && it.moveToFirst()) it.getString(index) else null
        }
    }

    /** Copies the picked file into the app's own directory, so deleting the
     * original from the gallery or the downloads folder changes nothing. */
    private fun copyToAdhan(path: String?): String? {
        if (path == null) return null
        val source = File(path)
        if (!source.exists()) return null
        return try {
            val dir = File(filesDir, "adhan").apply { mkdirs() }
            val name = source.name.substringAfterLast('_', source.name)
            val target = File(dir, "import_" + System.currentTimeMillis() + "_" + name)
            source.inputStream().use { input ->
                target.outputStream().use { output -> input.copyTo(output) }
            }
            source.delete()
            target.absolutePath
        } catch (e: Exception) {
            null
        }
    }

    private fun delete(path: String?) {
        if (path == null) return
        stopPlayback()
        File(path).delete()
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
        const val WIDGET_CHANNEL = "com.sakina.sakina_mobile/home_widget"
        const val SETTINGS_CHANNEL = "com.sakina.sakina_mobile/open_settings"
        const val RECORDER_CHANNEL = "com.sakina.sakina_mobile/adhan_recorder"
        const val UPDATE_CHANNEL = "com.sakina.sakina_mobile/update_installer"
        const val UPDATE_EVENTS = "com.sakina.sakina_mobile/update_download"
        const val MIC_REQUEST = 4711
        const val PICK_AUDIO_REQUEST = 4712
    }
}
