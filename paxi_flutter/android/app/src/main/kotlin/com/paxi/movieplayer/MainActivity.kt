package com.paxi.movieplayer

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.media.audiofx.AudioEffect
import android.media.audiofx.LoudnessEnhancer
import android.os.Handler
import android.os.Looper
import android.util.LongSparseArray
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.videoplayer.VideoPlayerPlugin
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private val playerControlsChannel = "com.paxi.movie/player_controls"
    private val audioBoostChannel = "com.paxi.movie/audio_boost"
    private val localVideoThumbnailChannel = "com.paxi.movie/local_video_thumbnails"
    private val audioEnhancers = mutableMapOf<Long, LoudnessEnhancer>()
    private val thumbnailExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            playerControlsChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setBrightness" -> {
                    val brightness = (call.argument<Number>("value")?.toFloat() ?: -1f)
                        .coerceIn(-1f, 1f)
                    val attributes = window.attributes
                    attributes.screenBrightness = brightness
                    window.attributes = attributes
                    result.success(null)
                }
                "setKeepScreenOn" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            audioBoostChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "releaseAllAudioBoosts" -> {
                    releaseAudioEnhancers()
                    result.success(null)
                }
                "setAudioBoost" -> {
                    val playerId = call.argument<Number>("playerId")?.toLong()
                    if (playerId == null || playerId < 0L) {
                        result.error(
                            "invalid_player",
                            "A valid video player ID is required.",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    val multiplier = (call.argument<Number>("multiplier")?.toDouble() ?: 1.0)
                        .coerceIn(1.0, 2.0)
                    try {
                        setAudioBoost(flutterEngine, playerId, multiplier)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error(
                            "audio_boost_unavailable",
                            error.message ?: "Android audio enhancement is unavailable.",
                            null
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            localVideoThumbnailChannel
        ).setMethodCallHandler { call, result ->
            if (call.method != "getThumbnail") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val path = call.argument<String>("path")
            if (path.isNullOrBlank()) {
                result.error("invalid_path", "A local video path is required.", null)
                return@setMethodCallHandler
            }

            val timeMs = (call.argument<Number>("timeMs")?.toLong() ?: 1000L)
                .coerceAtLeast(0L)
            val maxWidth = (call.argument<Number>("maxWidth")?.toInt() ?: 480)
                .coerceIn(160, 1024)

            thumbnailExecutor.execute {
                val thumbnail = runCatching {
                    val videoFile = File(path)
                    if (!videoFile.isFile) {
                        null
                    } else {
                        val retriever = MediaMetadataRetriever()
                        try {
                            retriever.setDataSource(videoFile.absolutePath)
                            val frame = retriever.getFrameAtTime(
                                timeMs * 1000L,
                                MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                            )

                            if (frame == null) {
                                null
                            } else {
                                try {
                                    val scale = minOf(1f, maxWidth.toFloat() / frame.width)
                                    val scaled = if (scale < 1f) {
                                        Bitmap.createScaledBitmap(
                                            frame,
                                            maxWidth,
                                            (frame.height * scale).toInt().coerceAtLeast(1),
                                            true
                                        )
                                    } else {
                                        frame
                                    }

                                    try {
                                        ByteArrayOutputStream().use { output ->
                                            if (scaled.compress(Bitmap.CompressFormat.JPEG, 65, output)) {
                                                output.toByteArray()
                                            } else {
                                                null
                                            }
                                        }
                                    } finally {
                                        if (scaled !== frame) {
                                            scaled.recycle()
                                        }
                                    }
                                } finally {
                                    frame.recycle()
                                }
                            }
                        } finally {
                            retriever.release()
                        }
                    }
                }.getOrNull()

                mainHandler.post {
                    result.success(thumbnail)
                }
            }
        }
    }

    /**
     * Applies gain only to the ExoPlayer instance owned by this Flutter video
     * controller. Android's LoudnessEnhancer requires the AudioTrack session
     * ID, so we resolve the active video_player_android instance and its
     * ExoPlayer session rather than changing the device-wide music stream.
     *
     * video_player_android does not expose this session through its public
     * Dart API. The lookup is deliberately isolated here so an upstream
     * plugin implementation change fails closed (the Dart UI falls back to
     * normal 100% volume) instead of applying global audio effects.
     */
    private fun setAudioBoost(
        flutterEngine: FlutterEngine,
        playerId: Long,
        multiplier: Double
    ) {
        val targetGainMb = ((multiplier.coerceIn(1.0, 2.0) - 1.0) * 602.0)
            .roundToInt()

        if (targetGainMb <= 0) {
            releaseAudioEnhancers()
            return
        }

        val plugin = flutterEngine.plugins.get(VideoPlayerPlugin::class.java)
            ?: throw IllegalStateException("The Android video player plugin is not attached.")
        val playersField = plugin.javaClass.getDeclaredField("videoPlayers").apply {
            isAccessible = true
        }
        val players = playersField.get(plugin) as? LongSparseArray<*>
            ?: throw IllegalStateException("The Android video player registry is unavailable.")
        val player = players.get(playerId)
            ?: throw IllegalStateException("The video player is no longer active.")
        val exoPlayerGetter = player.javaClass.methods.firstOrNull {
            it.name == "getExoPlayer" && it.parameterCount == 0
        } ?: throw IllegalStateException("This video player engine does not expose ExoPlayer.")
        val exoPlayer = exoPlayerGetter.invoke(player)
            ?: throw IllegalStateException("The video player has no active ExoPlayer instance.")
        val sessionId = (exoPlayer.javaClass.getMethod("getAudioSessionId")
            .invoke(exoPlayer) as? Number)?.toInt()
            ?: 0
        if (sessionId <= 0) {
            throw IllegalStateException("The video audio session is not ready yet.")
        }

        val enhancer = audioEnhancers[playerId] ?: LoudnessEnhancer(sessionId).also {
            audioEnhancers[playerId] = it
        }
        try {
            enhancer.setTargetGain(targetGainMb)
            val enableStatus = enhancer.setEnabled(true)
            if (enableStatus != AudioEffect.SUCCESS) {
                throw IllegalStateException(
                    "Android rejected the audio enhancement effect (status $enableStatus)."
                )
            }
        } catch (error: Exception) {
            audioEnhancers.remove(playerId)?.release()
            throw error
        }

        // PAXI has a single foreground player. Drop stale effects when a new
        // queue item becomes active, so old sessions never retain extra gain.
        audioEnhancers.keys.filter { it != playerId }.toList().forEach { staleId ->
            audioEnhancers.remove(staleId)?.release()
        }
    }

    private fun releaseAudioEnhancers() {
        audioEnhancers.values.toList().forEach { enhancer ->
            runCatching { enhancer.release() }
        }
        audioEnhancers.clear()
    }

    override fun onDestroy() {
        releaseAudioEnhancers()
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        thumbnailExecutor.shutdownNow()
        super.onDestroy()
    }
}
