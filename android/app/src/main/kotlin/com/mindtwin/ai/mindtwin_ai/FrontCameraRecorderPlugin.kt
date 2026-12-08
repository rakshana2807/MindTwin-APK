package com.mindtwin.ai.mindtwin_ai

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Matrix
import android.graphics.RectF
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.util.Size
import android.view.Surface
import android.view.TextureView
import android.view.View
import android.view.WindowManager
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import kotlin.math.abs

class FrontCameraRecorderPlugin(private val context: Context) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "com.mindtwin.ai/video_capture"
        const val VIEW_TYPE = "com.mindtwin.ai/front_camera_preview"
    }

    private var previewTextureView: TextureView? = null
    private var backgroundThread: HandlerThread? = null
    private var backgroundHandler: Handler? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private var cameraDevice: CameraDevice? = null
    private var captureSession: CameraCaptureSession? = null
    private var mediaRecorder: MediaRecorder? = null

    private var frontCameraId: String? = null
    private var sensorOrientation: Int = 270
    private var previewSize: Size = Size(1280, 720)
    private var videoSize: Size = Size(1280, 720)

    private var isRecording = false
    private var recordingStartMs = 0L
    private var currentOutputFile: File? = null
    private var pendingInitResult: MethodChannel.Result? = null

    fun registerWith(flutterEngine: FlutterEngine) {
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME
        ).setMethodCallHandler(this)

        flutterEngine.platformViewsController.registry.registerViewFactory(
            VIEW_TYPE,
            FrontCameraPreviewFactory(this)
        )
    }

    internal fun attachPreviewView(textureView: TextureView) {
        previewTextureView = textureView
        textureView.surfaceTextureListener = object : TextureView.SurfaceTextureListener {
            override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) {
                configurePreviewTransform(width, height)
                val result = pendingInitResult
                if (result != null) {
                    pendingInitResult = null
                    openFrontCamera(result)
                }
            }

            override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) {
                configurePreviewTransform(width, height)
            }

            override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean {
                stopAndCloseCamera()
                return true
            }

            override fun onSurfaceTextureUpdated(surface: SurfaceTexture) = Unit
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkAvailability" -> {
                val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
                val id = findFrontCameraId(manager)
                result.success(
                    mapOf(
                        "hasFrontCamera" to (id != null),
                        "cameraId" to id
                    )
                )
            }
            "initializeCamera" -> {
                if (!hasPermission(Manifest.permission.CAMERA)) {
                    result.error(
                        "CAMERA_PERMISSION_DENIED",
                        "Camera permission is required before previewing your front camera.",
                        null
                    )
                    return
                }
                val tv = previewTextureView
                if (tv != null && tv.isAvailable) {
                    openFrontCamera(result)
                } else {
                    pendingInitResult = result
                    mainHandler.postDelayed({
                        val pending = pendingInitResult
                        if (pending != null) {
                            pendingInitResult = null
                            if (previewTextureView?.isAvailable == true) {
                                openFrontCamera(pending)
                            } else {
                                pending.error(
                                    "PREVIEW_UNAVAILABLE",
                                    "Camera preview surface is not ready yet.",
                                    null
                                )
                            }
                        }
                    }, 1500)
                }
            }
            "startRecording" -> {
                val enableAudio = call.argument<Boolean>("enableAudio") ?: true
                startVideoRecording(enableAudio, result)
            }
            "stopRecording" -> {
                stopVideoRecording(result)
            }
            "discardTempFile" -> {
                val path = call.argument<String>("path")
                if (!path.isNullOrBlank()) {
                    try {
                        val target = File(path)
                        if (target.exists() && target.path.contains("video_checkins")) {
                            target.delete()
                        }
                    } catch (_: Exception) {
                    }
                }
                result.success(true)
            }
            "disposeCamera" -> {
                stopAndCloseCamera()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun hasPermission(permission: String): Boolean =
        ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED

    private fun startBackgroundThread() {
        if (backgroundThread != null) return
        backgroundThread = HandlerThread("MindTwinCameraThread").also { it.start() }
        backgroundHandler = Handler(backgroundThread!!.looper)
    }

    private fun stopBackgroundThread() {
        backgroundThread?.quitSafely()
        try {
            backgroundThread?.join(500)
        } catch (_: InterruptedException) {
        }
        backgroundThread = null
        backgroundHandler = null
    }

    private fun findFrontCameraId(manager: CameraManager): String? {
        return try {
            manager.cameraIdList.firstOrNull { id ->
                val chars = manager.getCameraCharacteristics(id)
                chars.get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_FRONT
            }
        } catch (_: Exception) {
            null
        }
    }

    @SuppressLint("MissingPermission")
    private fun openFrontCamera(result: MethodChannel.Result) {
        if (!hasPermission(Manifest.permission.CAMERA)) {
            result.error("CAMERA_PERMISSION_DENIED", "Camera permission denied.", null)
            return
        }
        val manager = context.getSystemService(Context.CAMERA_SERVICE) as CameraManager
        val camId = findFrontCameraId(manager)
        if (camId == null) {
            result.error("CAMERA_UNAVAILABLE", "No front-facing camera found on this device.", null)
            return
        }

        try {
            stopAndCloseCamera()
            startBackgroundThread()
            frontCameraId = camId
            val chars = manager.getCameraCharacteristics(camId)
            sensorOrientation = chars.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 270
            val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
            if (map != null) {
                val choices = map.getOutputSizes(SurfaceTexture::class.java)
                previewSize = chooseOptimalSize(choices, 1280, 720)
                val videoChoices = map.getOutputSizes(MediaRecorder::class.java)
                videoSize = chooseOptimalSize(videoChoices, 1280, 720)
            }

            var callbackCompleted = false
            manager.openCamera(camId, object : CameraDevice.StateCallback() {
                override fun onOpened(camera: CameraDevice) {
                    cameraDevice = camera
                    startCameraPreview()
                    if (!callbackCompleted) {
                        callbackCompleted = true
                        mainHandler.post { result.success(true) }
                    }
                }

                override fun onDisconnected(camera: CameraDevice) {
                    camera.close()
                    cameraDevice = null
                    if (!callbackCompleted) {
                        callbackCompleted = true
                        mainHandler.post {
                            result.error("CAMERA_DISCONNECTED", "Camera disconnected.", null)
                        }
                    }
                }

                override fun onError(camera: CameraDevice, error: Int) {
                    camera.close()
                    cameraDevice = null
                    if (!callbackCompleted) {
                        callbackCompleted = true
                        mainHandler.post {
                            result.error("CAMERA_ERROR", "Camera error code: $error", null)
                        }
                    }
                }
            }, backgroundHandler)
        } catch (e: Exception) {
            result.error("CAMERA_OPEN_FAILED", e.message ?: "Could not open front camera.", null)
        }
    }

    private fun startCameraPreview() {
        val device = cameraDevice ?: return
        val tv = previewTextureView ?: return
        val texture = tv.surfaceTexture ?: return
        try {
            closePreviewSession()
            texture.setDefaultBufferSize(previewSize.width, previewSize.height)
            val surface = Surface(texture)
            val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_PREVIEW)
            builder.addTarget(surface)

            @Suppress("DEPRECATION")
            device.createCaptureSession(
                listOf(surface),
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(session: CameraCaptureSession) {
                        if (cameraDevice == null) return
                        captureSession = session
                        builder.set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
                        try {
                            session.setRepeatingRequest(builder.build(), null, backgroundHandler)
                        } catch (_: Exception) {
                        }
                        mainHandler.post {
                            configurePreviewTransform(tv.width, tv.height)
                        }
                    }

                    override fun onConfigureFailed(session: CameraCaptureSession) = Unit
                },
                backgroundHandler
            )
        } catch (_: Exception) {
        }
    }

    private fun startVideoRecording(enableAudio: Boolean, result: MethodChannel.Result) {
        if (isRecording) {
            result.error("ALREADY_RECORDING", "A video recording is already in progress.", null)
            return
        }
        val device = cameraDevice
        val tv = previewTextureView
        val texture = tv?.surfaceTexture
        if (device == null || tv == null || texture == null || !tv.isAvailable) {
            result.error("CAMERA_NOT_READY", "Front camera preview is not ready.", null)
            return
        }
        if (enableAudio && !hasPermission(Manifest.permission.RECORD_AUDIO)) {
            result.error(
                "MIC_PERMISSION_DENIED",
                "Microphone permission is required when audio recording is enabled.",
                null
            )
            return
        }

        try {
            closePreviewSession()
            val dir = File(context.cacheDir, "video_checkins").apply { mkdirs() }
            val outFile = File(dir, "tmp_vcheckin_${System.currentTimeMillis()}.mp4")
            currentOutputFile = outFile

            val recorder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(context)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }

            if (enableAudio) {
                recorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            }
            recorder.setVideoSource(MediaRecorder.VideoSource.SURFACE)
            recorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            recorder.setOutputFile(outFile.absolutePath)
            recorder.setVideoEncodingBitRate(2_500_000)
            recorder.setVideoFrameRate(30)
            recorder.setVideoSize(videoSize.width, videoSize.height)
            recorder.setVideoEncoder(MediaRecorder.VideoEncoder.H264)
            if (enableAudio) {
                recorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
                recorder.setAudioEncodingBitRate(128_000)
                recorder.setAudioSamplingRate(44_100)
            }
            recorder.setOrientationHint(computeOrientationHint())
            recorder.prepare()
            mediaRecorder = recorder

            texture.setDefaultBufferSize(previewSize.width, previewSize.height)
            val previewSurface = Surface(texture)
            val recorderSurface = recorder.surface
            val surfaces = listOf(previewSurface, recorderSurface)

            val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD).apply {
                addTarget(previewSurface)
                addTarget(recorderSurface)
                set(CaptureRequest.CONTROL_MODE, CaptureRequest.CONTROL_MODE_AUTO)
            }

            @Suppress("DEPRECATION")
            device.createCaptureSession(
                surfaces,
                object : CameraCaptureSession.StateCallback() {
                    override fun onConfigured(session: CameraCaptureSession) {
                        captureSession = session
                        try {
                            session.setRepeatingRequest(builder.build(), null, backgroundHandler)
                            recorder.start()
                            isRecording = true
                            recordingStartMs = System.currentTimeMillis()
                            mainHandler.post { result.success(true) }
                        } catch (e: Exception) {
                            cleanupRecorderQuietly()
                            mainHandler.post {
                                result.error("RECORD_START_FAILED", e.message ?: "Unable to start recording.", null)
                            }
                        }
                    }

                    override fun onConfigureFailed(session: CameraCaptureSession) {
                        cleanupRecorderQuietly()
                        mainHandler.post {
                            result.error("RECORD_SESSION_FAILED", "Could not configure video recording session.", null)
                        }
                    }
                },
                backgroundHandler
            )
        } catch (e: Exception) {
            cleanupRecorderQuietly()
            result.error("RECORD_SETUP_FAILED", e.message ?: "Failed to prepare video recording.", null)
        }
    }

    private fun stopVideoRecording(result: MethodChannel.Result) {
        if (!isRecording) {
            result.error("NOT_RECORDING", "No active video recording.", null)
            return
        }
        val durationSec = ((System.currentTimeMillis() - recordingStartMs) / 1000L).toInt().coerceAtLeast(1)
        val outPath = currentOutputFile?.absolutePath
        isRecording = false

        try {
            captureSession?.stopRepeating()
            captureSession?.abortCaptures()
        } catch (_: Exception) {
        }

        try {
            mediaRecorder?.stop()
        } catch (e: Exception) {
            cleanupRecorderQuietly()
            currentOutputFile?.delete()
            currentOutputFile = null
            startCameraPreview()
            result.error("RECORD_STOP_FAILED", "Recording too short or interrupted: ${e.message}", null)
            return
        }

        cleanupRecorderQuietly()
        startCameraPreview()

        if (outPath.isNullOrBlank() || !File(outPath).exists()) {
            result.error("RECORD_MISSING", "Recorded video file could not be located.", null)
            return
        }
        result.success(
            mapOf(
                "path" to outPath,
                "durationSeconds" to durationSec
            )
        )
    }

    private fun computeOrientationHint(): Int {
        val windowManager = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        @Suppress("DEPRECATION")
        val rotation = windowManager.defaultDisplay.rotation
        val displayDegrees = when (rotation) {
            Surface.ROTATION_0 -> 0
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
        return (sensorOrientation + displayDegrees + 360) % 360
    }

    private fun configurePreviewTransform(viewWidth: Int, viewHeight: Int) {
        val tv = previewTextureView ?: return
        if (viewWidth == 0 || viewHeight == 0) return
        val matrix = Matrix()
        val viewRect = RectF(0f, 0f, viewWidth.toFloat(), viewHeight.toFloat())
        val bufferRect = RectF(0f, 0f, previewSize.height.toFloat(), previewSize.width.toFloat())
        val centerX = viewRect.centerX()
        val centerY = viewRect.centerY()
        bufferRect.offset(centerX - bufferRect.centerX(), centerY - bufferRect.centerY())
        matrix.setRectToRect(viewRect, bufferRect, Matrix.ScaleToFit.FILL)
        val scale = maxOf(
            viewHeight.toFloat() / previewSize.height.toFloat(),
            viewWidth.toFloat() / previewSize.width.toFloat()
        )
        matrix.postScale(scale, scale, centerX, centerY)
        tv.setTransform(matrix)
    }

    private fun chooseOptimalSize(choices: Array<Size>, targetW: Int, targetH: Int): Size {
        val suitable = choices.filter { it.width <= 1280 && it.height <= 720 }
        val pool = if (suitable.isNotEmpty()) suitable else choices.toList()
        return pool.minByOrNull { abs(it.width * it.height - targetW * targetH) } ?: Size(640, 480)
    }

    private fun cleanupRecorderQuietly() {
        try {
            mediaRecorder?.reset()
        } catch (_: Exception) {
        }
        try {
            mediaRecorder?.release()
        } catch (_: Exception) {
        }
        mediaRecorder = null
    }

    private fun closePreviewSession() {
        try {
            captureSession?.close()
        } catch (_: Exception) {
        }
        captureSession = null
    }

    fun stopAndCloseCamera() {
        isRecording = false
        cleanupRecorderQuietly()
        closePreviewSession()
        try {
            cameraDevice?.close()
        } catch (_: Exception) {
        }
        cameraDevice = null
        stopBackgroundThread()
    }
}

class FrontCameraPreviewFactory(
    private val plugin: FrontCameraRecorderPlugin
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val textureView = TextureView(context)
        plugin.attachPreviewView(textureView)
        return object : PlatformView {
            override fun getView(): View = textureView
            override fun dispose() {
                plugin.stopAndCloseCamera()
            }
        }
    }
}
