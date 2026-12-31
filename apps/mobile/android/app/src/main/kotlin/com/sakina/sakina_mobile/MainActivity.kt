package com.sakina.sakina_mobile

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.provider.OpenableColumns
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.provider.Settings
import java.io.File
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
        const val CHANNEL = "com.sakina.sakina_mobile/open_url"
        const val SETTINGS_CHANNEL = "com.sakina.sakina_mobile/open_settings"
        const val RECORDER_CHANNEL = "com.sakina.sakina_mobile/adhan_recorder"
        const val MIC_REQUEST = 4711
        const val PICK_AUDIO_REQUEST = 4712
    }
}
