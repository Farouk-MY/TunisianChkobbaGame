package com.example.chkobba_tn

import android.graphics.Bitmap
import android.media.AudioAttributes
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import android.view.Surface
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class MainActivity : FlutterActivity() {
    companion object {
        private const val VIDEO_CHANNEL = "chkobba_tn/reaction_video"
    }

    private data class VideoSession(
        val producer: TextureRegistry.SurfaceProducer,
        var surface: Surface?,
        var mediaPlayer: MediaPlayer?,
        val released: AtomicBoolean = AtomicBoolean(false),
    )

    private var videoChannel: MethodChannel? = null
    private val sessions = ConcurrentHashMap<Long, VideoSession>()
    private val thumbnailCache = ConcurrentHashMap<String, ByteArray>()
    private val thumbnailExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, VIDEO_CHANNEL)
        videoChannel = channel
        channel.setMethodCallHandler { call, result ->
            handleVideoMethodCall(flutterEngine, channel, call, result)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        disposeAllSessions()
        videoChannel?.setMethodCallHandler(null)
        videoChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        disposeAllSessions()
        thumbnailExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun handleVideoMethodCall(
        flutterEngine: FlutterEngine,
        channel: MethodChannel,
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        when (call.method) {
            "create" -> {
                val assetPath = call.argument<String>("assetPath")
                val volume = (call.argument<Double>("volume") ?: 0.8).toFloat().coerceIn(0f, 1f)
                if (assetPath.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "assetPath is required", null)
                    return
                }
                createVideoSession(flutterEngine, channel, assetPath, volume, result)
            }

            "thumbnail" -> {
                val assetPath = call.argument<String>("assetPath")
                val timeUs = (call.argument<Number>("timeUs")?.toLong()) ?: 1_200_000L
                if (assetPath.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "assetPath is required", null)
                    return
                }
                extractThumbnail(assetPath, timeUs, result)
            }

            "replay" -> {
                val textureId = call.argument<Number>("textureId")?.toLong()
                val session = if (textureId != null) sessions[textureId] else null
                val mp = session?.mediaPlayer
                if (session == null || session.released.get() || mp == null) {
                    result.success(false)
                    return
                }
                try {
                    mp.seekTo(0)
                    mp.start()
                    result.success(true)
                } catch (e: Exception) {
                    result.error("REPLAY_FAILED", e.message, null)
                }
            }

            "setVolume" -> {
                val textureId = call.argument<Number>("textureId")?.toLong()
                val volume = (call.argument<Double>("volume") ?: 0.8).toFloat().coerceIn(0f, 1f)
                val session = if (textureId != null) sessions[textureId] else null
                try {
                    session?.mediaPlayer?.setVolume(volume, volume)
                    result.success(null)
                } catch (_: Exception) {
                    result.success(null)
                }
            }

            "dispose" -> {
                val textureId = call.argument<Number>("textureId")?.toLong()
                if (textureId != null) {
                    disposeSession(textureId)
                }
                result.success(null)
            }

            "disposeAll" -> {
                disposeAllSessions()
                result.success(null)
            }

            else -> result.notImplemented()
        }
    }

    private fun createVideoSession(
        flutterEngine: FlutterEngine,
        channel: MethodChannel,
        assetPath: String,
        volume: Float,
        result: MethodChannel.Result,
    ) {
        val lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(assetPath)
        val producer = flutterEngine.renderer.createSurfaceProducer()
        val textureId = producer.id()
        val replied = AtomicBoolean(false)

        val mp = MediaPlayer()
        val surface = producer.surface
        val session = VideoSession(
            producer = producer,
            surface = surface,
            mediaPlayer = mp,
        )
        sessions[textureId] = session

        producer.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
            override fun onSurfaceAvailable() {
                if (!session.released.get()) {
                    try {
                        val newSurface = producer.surface
                        session.surface = newSurface
                        session.mediaPlayer?.setSurface(newSurface)
                    } catch (_: Exception) {
                    }
                }
            }

            override fun onSurfaceCleanup() {
                try {
                    session.mediaPlayer?.setSurface(null)
                } catch (_: Exception) {
                }
            }
        })

        try {
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_GAME)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            setMediaPlayerAssetSource(mp, lookupKey, assetPath)
            mp.setSurface(surface)
            mp.isLooping = false
            mp.setVolume(volume, volume)

            mp.setOnPreparedListener { prepared ->
                if (session.released.get()) {
                    disposeSession(textureId)
                    if (replied.compareAndSet(false, true)) {
                        result.error("DISPOSED", "Session disposed before prepared", null)
                    }
                    return@setOnPreparedListener
                }
                val w = prepared.videoWidth.coerceAtLeast(1)
                val h = prepared.videoHeight.coerceAtLeast(1)
                val dur = prepared.duration.coerceAtLeast(1)
                try {
                    producer.setSize(w, h)
                    prepared.start()
                    if (replied.compareAndSet(false, true)) {
                        result.success(
                            mapOf(
                                "textureId" to textureId,
                                "width" to w,
                                "height" to h,
                                "durationMs" to dur,
                            ),
                        )
                    }
                } catch (e: Exception) {
                    disposeSession(textureId)
                    if (replied.compareAndSet(false, true)) {
                        result.error("START_ERROR", e.message, null)
                    }
                }
            }

            mp.setOnCompletionListener {
                if (!session.released.get()) {
                    mainHandler.post {
                        channel.invokeMethod("onCompleted", mapOf("textureId" to textureId))
                    }
                }
            }

            mp.setOnErrorListener { _, what, extra ->
                disposeSession(textureId)
                if (replied.compareAndSet(false, true)) {
                    result.error("MEDIA_ERROR", "MediaPlayer error what=$what extra=$extra", null)
                } else {
                    mainHandler.post {
                        channel.invokeMethod(
                            "onError",
                            mapOf("textureId" to textureId, "message" to "what=$what extra=$extra"),
                        )
                    }
                }
                true
            }

            mp.prepareAsync()
        } catch (e: Exception) {
            disposeSession(textureId)
            if (replied.compareAndSet(false, true)) {
                result.error("INIT_ERROR", e.message, null)
            }
        }
    }

    private fun setMediaPlayerAssetSource(
        mp: MediaPlayer,
        lookupKey: String,
        assetPath: String,
    ) {
        try {
            applicationContext.assets.openFd(lookupKey).use { afd ->
                mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            }
        } catch (_: Exception) {
            val cached = copyAssetToCache(lookupKey, assetPath)
            mp.setDataSource(cached.absolutePath)
        }
    }

    private fun copyAssetToCache(lookupKey: String, assetPath: String): File {
        val safeName = "rv_" + assetPath.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val outFile = File(applicationContext.cacheDir, safeName)
        if (!outFile.exists() || outFile.length() == 0L) {
            applicationContext.assets.open(lookupKey).use { input ->
                FileOutputStream(outFile).use { output ->
                    input.copyTo(output)
                }
            }
        }
        return outFile
    }

    private fun extractThumbnail(
        assetPath: String,
        timeUs: Long,
        result: MethodChannel.Result,
    ) {
        val cachedBytes = thumbnailCache[assetPath]
        if (cachedBytes != null) {
            result.success(cachedBytes)
            return
        }

        val lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(assetPath)
        thumbnailExecutor.execute {
            val retriever = MediaMetadataRetriever()
            try {
                try {
                    applicationContext.assets.openFd(lookupKey).use { afd ->
                        retriever.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    }
                } catch (_: Exception) {
                    val file = copyAssetToCache(lookupKey, assetPath)
                    retriever.setDataSource(file.absolutePath)
                }

                val frame = retriever.getFrameAtTime(
                    timeUs,
                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                ) ?: retriever.getFrameAtTime(0L)

                if (frame == null) {
                    mainHandler.post { result.success(null) }
                    return@execute
                }

                val targetW = 256
                val scaled: Bitmap = if (frame.width > targetW) {
                    val targetH = ((frame.height.toFloat() / frame.width.toFloat()) * targetW)
                        .toInt()
                        .coerceAtLeast(1)
                    Bitmap.createScaledBitmap(frame, targetW, targetH, true).also {
                        if (it != frame) frame.recycle()
                    }
                } else {
                    frame
                }

                val stream = ByteArrayOutputStream()
                scaled.compress(Bitmap.CompressFormat.JPEG, 88, stream)
                scaled.recycle()
                val bytes = stream.toByteArray()
                thumbnailCache[assetPath] = bytes
                mainHandler.post { result.success(bytes) }
            } catch (_: Exception) {
                mainHandler.post { result.success(null) }
            } finally {
                try {
                    retriever.release()
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun disposeSession(textureId: Long) {
        val session = sessions.remove(textureId) ?: return
        if (!session.released.compareAndSet(false, true)) return
        try {
            session.mediaPlayer?.setOnPreparedListener(null)
            session.mediaPlayer?.setOnCompletionListener(null)
            session.mediaPlayer?.setOnErrorListener(null)
            try {
                if (session.mediaPlayer?.isPlaying == true) {
                    session.mediaPlayer?.stop()
                }
            } catch (_: Exception) {
            }
            session.mediaPlayer?.reset()
            session.mediaPlayer?.release()
        } catch (_: Exception) {
        }
        session.mediaPlayer = null
        try {
            session.surface?.release()
        } catch (_: Exception) {
        }
        session.surface = null
        try {
            session.producer.release()
        } catch (_: Exception) {
        }
    }

    private fun disposeAllSessions() {
        val ids = sessions.keys.toList()
        for (id in ids) {
            disposeSession(id)
        }
    }
}
