package com.qazvu.qazvuwork

import android.Manifest
import android.app.Activity
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Everything that must outlive the screen during a call. Main thread only. */
object CallBridge {
    var activity: Activity? = null

    private var engine: FlutterEngine? = null
    private var callActive = false
    private var tracking = false
    private var recorder: CallRecorder? = null
    private var player: MediaPlayer? = null
    private val unsaved = mutableSetOf<String>() // recordings waiting for Save/Discard
    private val main = Handler(Looper.getMainLooper())

    val keepEngine: Boolean get() = callActive || tracking || unsaved.isNotEmpty()

    fun engine(context: Context): FlutterEngine =
        engine ?: FlutterEngine(context.applicationContext).also { engine = it }

    fun forgetEngine(context: Context) {
        context.stopService(Intent(context, CallAudioService::class.java))
        stopTune()
        engine = null
    }

    private fun stopTune() {
        player?.release()
        player = null
    }

    private fun playTune(path: String, loop: Boolean) {
        stopTune()
        val next = MediaPlayer()
        try {
            next.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_VOICE_COMMUNICATION_SIGNALLING)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            next.setDataSource(path)
            next.isLooping = loop
            next.setOnCompletionListener { if (player === it) stopTune() }
            next.prepare() // small local file
            next.start()
            player = next
        } catch (e: Exception) {
            next.release()
        }
    }

    fun attach(app: Context, flutterEngine: FlutterEngine) {
        val audio = app.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "qazvuwork/call")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        start(app)
                        result.success(null)
                    }
                    "stop" -> {
                        stop(app, audio)
                        result.success(null)
                    }
                    "openPaymentApp" ->
                        result.success(openPaymentApp(call.argument<String>("url")))
                    "tracking" -> {
                        tracking = call.argument<Boolean>("on") == true
                        if (!tracking) releaseIfIdle(app)
                        result.success(null)
                    }
                    // Needs no phone permission.
                    "audioMode" -> result.success(
                        when (audio.mode) {
                            AudioManager.MODE_IN_CALL -> "phone"
                            AudioManager.MODE_IN_COMMUNICATION -> "voip"
                            AudioManager.MODE_RINGTONE -> "ringing"
                            else -> "idle"
                        }
                    )
                    "startRecording" -> result.success(
                        startRecording(app, call.argument("localId"), call.argument("remoteId"))
                    )
                    "muteRecording" -> {
                        recorder?.micMuted = call.argument<Boolean>("mic") == true
                        recorder?.paused = call.argument<Boolean>("all") == true
                        result.success(null)
                    }
                    "stopRecording" -> {
                        val path = recorder?.stop()
                        recorder = null
                        result.success(path)
                    }
                    "saveRecording" -> save(app, call.argument("path"), result)
                    "tuneDir" -> result.success(File(app.cacheDir, "tunes").apply { mkdirs() }.path)
                    "playTune" -> {
                        call.argument<String>("path")?.let { playTune(it, call.argument<Boolean>("loop") == true) }
                        result.success(null)
                    }
                    "stopTune" -> {
                        stopTune()
                        result.success(null)
                    }
                    "discardRecording" -> {
                        call.argument<String>("path")?.let {
                            File(it).delete()
                            unsaved.remove(it)
                        }
                        releaseIfIdle(app)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun start(app: Context) {
        callActive = true
        try {
            // The app is on screen here, so a plain start is allowed.
            app.startService(Intent(app, CallAudioService::class.java))
        } catch (e: Exception) {
            // Already in the background; nothing to do.
        }
        // Android 13+: without this the call still runs, but its notification is hidden.
        val screen = activity ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            screen.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            screen.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 41)
        }
    }

    private fun stop(app: Context, audio: AudioManager) {
        if (!callActive) return
        callActive = false
        app.stopService(Intent(app, CallAudioService::class.java))
        // Give up our audio mode so the next "am I on another call?" check is right.
        main.postDelayed({ if (!callActive) audio.mode = AudioManager.MODE_NORMAL }, 500)
        releaseIfIdle(app)
    }

    /** Swiped away during a call: once the call is over, shut Flutter down too. */
    private fun openPaymentApp(url: String?): Boolean {
        val screen = activity ?: return false
        if (url == null) return false
        return try {
            val intent = if (url.startsWith("intent:")) {
                Intent.parseUri(url, Intent.URI_INTENT_SCHEME)
            } else {
                Intent(Intent.ACTION_VIEW, Uri.parse(url))
            }
            if (intent.data?.scheme !in setOf("upi", "tez", "gpay", "phonepe", "paytmmp", "bhim", "credpay")) {
                return false
            }
            intent.action = Intent.ACTION_VIEW
            intent.addCategory(Intent.CATEGORY_BROWSABLE)
            intent.component = null
            intent.selector = null
            intent.flags = 0
            intent.replaceExtras(null as android.os.Bundle?)
            screen.startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun releaseIfIdle(app: Context) {
        main.postDelayed({
            if (activity == null && !keepEngine) {
                engine?.destroy()
                forgetEngine(app)
            }
        }, 3000)
    }

    private fun startRecording(app: Context, localId: String?, remoteId: String?): Boolean {
        if (localId == null || remoteId == null || recorder != null) return false
        val file = File(app.cacheDir, "call_${System.currentTimeMillis()}.wav")
        return try {
            recorder = CallRecorder(file).apply { start(localId, remoteId) }
            unsaved.add(file.path)
            true
        } catch (e: Exception) {
            file.delete()
            false
        }
    }

    /** Copies a recording to Music/QazvuWork. Replies with where it went, or null. */
    private fun save(app: Context, path: String?, result: MethodChannel.Result) {
        if (path == null || path !in unsaved) return result.success(null)
        Thread {
            val saved = try {
                copyToStorage(app, File(path))
            } catch (e: Exception) {
                null
            }
            main.post {
                if (saved != null) {
                    File(path).delete()
                    unsaved.remove(path)
                    releaseIfIdle(app)
                }
                result.success(saved)
            }
        }.start()
    }

    private fun copyToStorage(app: Context, source: File): String {
        val name = "Call_" + SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date()) + ".wav"
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // Older Android: the app's own folder, which needs no storage permission.
            val target = File(app.getExternalFilesDir(Environment.DIRECTORY_MUSIC), name)
            source.copyTo(target, overwrite = true)
            return target.path
        }
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, name)
            put(MediaStore.Audio.Media.MIME_TYPE, "audio/wav")
            put(MediaStore.Audio.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/QazvuWork")
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val resolver = app.contentResolver
        val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)!!
        try {
            resolver.openOutputStream(uri)!!.use { out -> source.inputStream().use { it.copyTo(out) } }
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }
        values.clear()
        values.put(MediaStore.Audio.Media.IS_PENDING, 0)
        resolver.update(uri, values, null, null)
        return "Music/QazvuWork/$name"
    }
}
