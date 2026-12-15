package com.paxi.movieplayer

import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.os.Handler
import android.os.Looper
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val playerControlsChannel = "com.paxi.movie/player_controls"
    private val localVideoThumbnailChannel = "com.paxi.movie/local_video_thumbnails"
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

    override fun onDestroy() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        thumbnailExecutor.shutdownNow()
        super.onDestroy()
    }
}
