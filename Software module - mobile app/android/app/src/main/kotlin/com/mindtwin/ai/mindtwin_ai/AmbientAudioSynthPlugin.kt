package com.mindtwin.ai.mindtwin_ai

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread
import kotlin.math.PI
import kotlin.math.sin
import kotlin.random.Random

class AmbientAudioSynthPlugin : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "com.mindtwin.ai/ambient_audio"
    }

    @Volatile
    private var isPlaying = false

    @Volatile
    private var isPaused = false

    @Volatile
    private var currentMode = "off"

    private var workerThread: Thread? = null

    fun registerWith(flutterEngine: FlutterEngine) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        ).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "startAmbient" -> {
                val mode = call.argument<String>("mode") ?: "harmony"
                startAmbient(mode)
                result.success(true)
            }
            "setPaused" -> {
                isPaused = call.argument<Boolean>("paused") ?: false
                result.success(true)
            }
            "stopAmbient" -> {
                stopAmbient()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun startAmbient(mode: String) {
        if (mode == "off") {
            stopAmbient()
            return
        }
        currentMode = mode
        isPaused = false
        if (isPlaying) return

        isPlaying = true
        workerThread = thread(start = true, isDaemon = true, name = "MindTwinAmbientAudio") {
            val sampleRate = 22050
            val chunkSamples = 2048
            val minBuf = AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val bufferSize = maxOf(minBuf, chunkSamples * 2)

            val track = try {
                AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(bufferSize)
                    .setTransferMode(AudioTrack.MODE_STREAM)
                    .build()
            } catch (_: Exception) {
                isPlaying = false
                return@thread
            }

            try {
                track.play()
                val pcm = ShortArray(chunkSamples)
                var sampleIndex = 0L
                var brown = 0.0
                val rng = Random(42)

                while (isPlaying) {
                    if (isPaused) {
                        pcm.fill(0)
                        track.write(pcm, 0, pcm.size)
                        Thread.sleep(60)
                        continue
                    }

                    for (i in 0 until chunkSamples) {
                        val t = (sampleIndex + i).toDouble() / sampleRate.toDouble()
                        val lfo = 0.65 + 0.35 * sin(2.0 * PI * 0.11 * t)
                        val wave = if (currentMode == "rain") {
                            val white = rng.nextDouble(-1.0, 1.0)
                            brown = (brown + 0.03 * white).coerceIn(-1.0, 1.0)
                            brown * 0.22 * lfo
                        } else {
                            // Warm soothing 174Hz + 261.6Hz pure harmonic pad
                            val base = sin(2.0 * PI * 174.0 * t)
                            val fifth = sin(2.0 * PI * 261.6 * t) * 0.5
                            ((base + fifth) / 1.5) * 0.14 * lfo
                        }
                        pcm[i] = (wave * Short.MAX_VALUE).toInt()
                            .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
                            .toShort()
                    }
                    sampleIndex += chunkSamples
                    track.write(pcm, 0, pcm.size)
                }
            } catch (_: Exception) {
            } finally {
                try {
                    track.stop()
                } catch (_: Exception) {
                }
                try {
                    track.release()
                } catch (_: Exception) {
                }
            }
        }
    }

    fun setPausedFromLifecycle(paused: Boolean) {
        if (isPlaying) {
            isPaused = paused
        }
    }

    fun stopAmbient() {
        isPlaying = false
        isPaused = false
        currentMode = "off"
        workerThread?.interrupt()
        workerThread = null
    }
}
