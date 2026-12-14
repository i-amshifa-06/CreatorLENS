package com.creatorlens.app

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.BatteryManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.creatorlens.app.camera.CameraSessionController
import com.creatorlens.app.camera.CapabilityProbe
import com.creatorlens.app.camera.PlaybackController
import com.creatorlens.app.camera.StorageMonitor
import com.creatorlens.app.camera.ThermalMonitor
import com.creatorlens.app.camera.encode.PostCropExporter
import com.creatorlens.app.camera.encode.RecordingCoordinator
import com.creatorlens.app.camera.encode.VideoExporter
import io.flutter.plugin.common.PluginRegistry
import io.flutter.view.TextureRegistry
import kotlinx.coroutines.CancellableContinuation
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import java.io.File
import kotlin.coroutines.resume

class PigeonApiImpl(
    private val activity: Activity,
    textureRegistry: TextureRegistry,
    private val eventApi: CameraEventFlutterApi,
) : CameraHostApi, PluginRegistry.RequestPermissionsResultListener {

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private val capabilityProbe = CapabilityProbe(activity)
    private val storageMonitor = StorageMonitor(activity)
    private val cameraController = CameraSessionController(
        context = activity,
        textureRegistry = textureRegistry,
        eventApi = eventApi,
    )
    private val playbackController = PlaybackController(textureRegistry)
    private val postCropExporter = PostCropExporter(activity, storageMonitor)
    private val videoExporter = VideoExporter(activity, storageMonitor)

    private lateinit var recordingCoordinator: RecordingCoordinator
    private val thermalMonitor = ThermalMonitor(activity) { level ->
        recordingCoordinator.handleThermalLevelChanged(level)
        scope.launch {
            try {
                eventApi.onCameraEvent(
                    CameraEvent(
                        type = CameraEventType.THERMAL_CHANGED,
                        message = "Thermal status: ${level.name}",
                        thermalLevel = level,
                    ),
                )
            } catch (_: Throwable) {
            }
        }
    }

    init {
        recordingCoordinator = RecordingCoordinator(
            context = activity,
            glRenderer = cameraController.glRenderer,
            storageMonitor = storageMonitor,
            thermalMonitor = thermalMonitor,
            eventApi = eventApi,
        )
        thermalMonitor.start()
    }

    private var pendingPermissionContinuation: CancellableContinuation<PermissionSnapshot>? = null
    private var requestedPermissionsOnce = false

    fun emitHardwareShutterPressed() {
        scope.launch {
            try {
                eventApi.onCameraEvent(
                    CameraEvent(
                        type = CameraEventType.HARDWARE_SHUTTER_PRESSED,
                        message = "Hardware shutter pressed",
                    ),
                )
            } catch (_: Throwable) {
            }
        }
    }

    override suspend fun checkPermissions(): PermissionSnapshot {
        return currentPermissionSnapshot()
    }

    override suspend fun requestCameraAndMicPermissions(): PermissionSnapshot {
        val current = currentPermissionSnapshot()
        if (current.camera == PermissionState.GRANTED &&
            current.microphone == PermissionState.GRANTED
        ) {
            return current
        }

        requestedPermissionsOnce = true
        return suspendCancellableCoroutine { cont ->
            pendingPermissionContinuation = cont
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO),
                PERMISSION_REQUEST_CODE,
            )
            cont.invokeOnCancellation {
                if (pendingPermissionContinuation === cont) {
                    pendingPermissionContinuation = null
                }
            }
        }
    }

    override suspend fun openAppSettings(): Boolean {
        return try {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", activity.packageName, null),
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    override suspend fun probeCapabilities(): DeviceCapabilities {
        return withContext(Dispatchers.IO) {
            capabilityProbe.probe()
        }
    }

    override suspend fun runDualDryRun(cameraId: String, codec: VideoCodecType): DryRunResult {
        val perms = currentPermissionSnapshot()
        if (perms.camera != PermissionState.GRANTED) {
            throw FlutterError(
                "PERMISSION_DENIED",
                "Camera permission is required for live dual-encoder dry run.",
                null,
            )
        }
        cameraController.ensurePreviewRunning(cameraId)
        return try {
            recordingCoordinator.runDualDryRun(codec)
        } catch (t: Throwable) {
            android.util.Log.e("CreatorLensBridge", "runDualDryRun failed for camera=$cameraId codec=$codec", t)
            throw t
        }
    }

    override suspend fun startPreview(cameraId: String?): PreviewSessionInfo {
        val perms = currentPermissionSnapshot()
        if (perms.camera != PermissionState.GRANTED) {
            throw FlutterError(
                "PERMISSION_DENIED",
                "Camera permission is required before starting preview.",
                null,
            )
        }
        return cameraController.startPreview(cameraId)
    }

    override suspend fun stopPreview() {
        if (recordingCoordinator.isRecording()) {
            try {
                recordingCoordinator.stopRecording()
            } catch (_: Throwable) {
            }
        }
        cameraController.stopPreview()
    }

    override suspend fun switchCamera(cameraId: String): PreviewSessionInfo {
        if (recordingCoordinator.isRecording()) {
            throw FlutterError(
                "RECORDING_ACTIVE",
                "Stop active recording before switching cameras.",
                null,
            )
        }
        return cameraController.switchCamera(cameraId)
    }

    override suspend fun setTargetFps(fps: Long) {
        if (recordingCoordinator.isRecording()) {
            throw FlutterError(
                "RECORDING_ACTIVE",
                "Stop active recording before changing frame rate.",
                null,
            )
        }
        cameraController.setTargetFps(fps.toInt())
    }

    override suspend fun applyManualControls(controls: ManualControlsConfig) {
        cameraController.applyManualControls(controls)
    }

    override suspend fun applyColorLook(look: ColorLookConfig) {
        if (recordingCoordinator.isRecording()) {
            throw FlutterError(
                "RECORDING_ACTIVE",
                "Stop active recording before changing color preset or look.",
                null,
            )
        }
        cameraController.glRenderer.updateColorLook(look)
    }

    override suspend fun triggerTapToFocus(normalizedX: Double, normalizedY: Double) {
        cameraController.triggerTapToFocus(normalizedX, normalizedY)
    }

    override suspend fun updateLiveCrop(crop: CropWindowConfig) {
        recordingCoordinator.updateLiveCrop(crop)
    }

    override suspend fun getStorageStatus(totalBitrateBps: Long): StorageStatus {
        return withContext(Dispatchers.IO) {
            storageMonitor.getStatus(totalBitrateBps)
        }
    }

    override suspend fun getBatteryPercent(): Long {
        val bm = activity.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        val pct = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
        return if (pct in 0..100) pct.toLong() else -1L
    }

    override suspend fun startRecording(config: RecordingConfig): String {
        val perms = currentPermissionSnapshot()
        if (perms.camera != PermissionState.GRANTED) {
            throw FlutterError(
                "PERMISSION_DENIED",
                "Camera permission is required before recording.",
                null,
            )
        }
        if (config.enableAudio && perms.microphone != PermissionState.GRANTED) {
            throw FlutterError(
                "MIC_PERMISSION_DENIED",
                "Microphone permission is required for audio recording.",
                null,
            )
        }
        return try {
            recordingCoordinator.startRecording(config)
        } catch (t: Throwable) {
            android.util.Log.e("CreatorLensBridge", "startRecording failed for session=${config.sessionId}", t)
            throw t
        }
    }

    override suspend fun pauseRecording() {
        recordingCoordinator.pauseRecording()
    }

    override suspend fun resumeRecording() {
        recordingCoordinator.resumeRecording()
    }

    override suspend fun stopRecording(): RecordingSessionResult {
        return recordingCoordinator.stopRecording()
    }

    override suspend fun runTierCPostExport(request: PostExportRequest): RecordedFileOutput {
        return postCropExporter.export(request) { progress ->
            scope.launch {
                try {
                    eventApi.onCameraEvent(
                        CameraEvent(
                            type = CameraEventType.POST_EXPORT_PROGRESS,
                            message = "Generating 9:16 portrait...",
                            sessionId = request.sessionId,
                            exportProgress = progress,
                        ),
                    )
                } catch (_: Throwable) {
                }
            }
        }
    }

    override suspend fun cancelTierCPostExport() {
        postCropExporter.cancel()
    }

    override suspend fun inspectVideoFile(filePath: String): VideoFileInspection {
        return withContext(Dispatchers.IO) {
            videoExporter.inspect(filePath)
        }
    }

    override suspend fun exportVideo(request: ExportVideoRequest): RecordedFileOutput {
        return videoExporter.export(request) { progress ->
            scope.launch {
                try {
                    eventApi.onCameraEvent(
                        CameraEvent(
                            type = CameraEventType.POST_EXPORT_PROGRESS,
                            message = "Exporting video...",
                            sessionId = request.sessionId,
                            exportProgress = progress,
                        ),
                    )
                } catch (_: Throwable) {
                }
            }
        }
    }

    override suspend fun cancelExport() {
        videoExporter.cancel()
    }

    override suspend fun shareFile(filePath: String, mimeType: String): Boolean {
        return try {
            val file = File(filePath)
            if (!file.exists()) return false
            val uri = FileProvider.getUriForFile(
                activity,
                "${activity.packageName}.fileprovider",
                file,
            )
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(Intent.createChooser(intent, "Share Video"))
            true
        } catch (_: Throwable) {
            false
        }
    }

    override suspend fun openPlaybackTexture(filePath: String): PlaybackSessionInfo {
        return playbackController.open(filePath)
    }

    override suspend fun setPlaybackPlaying(playing: Boolean) {
        playbackController.setPlaying(playing)
    }

    override suspend fun seekPlayback(positionMs: Long) {
        playbackController.seekTo(positionMs)
    }

    override suspend fun closePlaybackTexture() {
        playbackController.close()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != PERMISSION_REQUEST_CODE) return false
        val cont = pendingPermissionContinuation
        pendingPermissionContinuation = null
        if (cont != null && cont.isActive) {
            cont.resume(currentPermissionSnapshot())
        }
        return true
    }

    fun dispose() {
        thermalMonitor.stop()
        postCropExporter.cancel()
        videoExporter.cancel()
        playbackController.close()
        if (recordingCoordinator.isRecording()) {
            runBlocking {
                try {
                    recordingCoordinator.stopRecording()
                } catch (_: Throwable) {
                }
            }
        }
        cameraController.stopPreview()
    }

    private fun currentPermissionSnapshot(): PermissionSnapshot {
        return PermissionSnapshot(
            camera = permissionStateFor(Manifest.permission.CAMERA),
            microphone = permissionStateFor(Manifest.permission.RECORD_AUDIO),
            photosAddOnly = PermissionState.GRANTED,
        )
    }

    private fun permissionStateFor(permission: String): PermissionState {
        val granted = ContextCompat.checkSelfPermission(activity, permission) ==
            PackageManager.PERMISSION_GRANTED
        if (granted) return PermissionState.GRANTED

        val shouldShowRationale =
            ActivityCompat.shouldShowRequestPermissionRationale(activity, permission)
        return if (requestedPermissionsOnce && !shouldShowRationale) {
            PermissionState.PERMANENTLY_DENIED
        } else {
            PermissionState.DENIED
        }
    }

    companion object {
        private const val PERMISSION_REQUEST_CODE = 4201
    }
}
