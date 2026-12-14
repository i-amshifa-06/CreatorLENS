package com.creatorlens.app

import android.app.Activity
import android.content.Intent
import android.util.Log
import android.view.KeyEvent
import com.creatorlens.app.camera.SafDocumentHelper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pigeonApiImpl: PigeonApiImpl? = null
    private var pendingCubePickerResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val eventApi = CameraEventFlutterApi(messenger)
        val impl = PigeonApiImpl(
            activity = this,
            textureRegistry = flutterEngine.renderer,
            eventApi = eventApi,
        )
        pigeonApiImpl = impl
        CameraHostApi.setUp(messenger, impl)

        MethodChannel(messenger, DOCUMENT_PICKER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickCubeDocument" -> {
                    if (pendingCubePickerResult != null) {
                        result.error("PICKER_ACTIVE", "A file picker is already open.", null)
                        return@setMethodCallHandler
                    }
                    pendingCubePickerResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    try {
                        startActivityForResult(intent, SAF_PICK_CUBE_REQUEST)
                    } catch (t: Throwable) {
                        pendingCubePickerResult = null
                        Log.e(TAG, "Unable to launch system file picker", t)
                        result.error(
                            "PICKER_UNAVAILABLE",
                            "No file manager app is available to browse files.",
                            null,
                        )
                    }
                }

                "readPathOrUri" -> {
                    val path = call.argument<String>("path").orEmpty()
                    Thread({
                        try {
                            val doc = SafDocumentHelper.readPathOrUri(contentResolver, path)
                            runOnUiThread {
                                result.success(
                                    mapOf(
                                        "displayName" to doc.displayName,
                                        "uri" to doc.uri,
                                        "content" to doc.content,
                                        "sizeBytes" to doc.sizeBytes,
                                    ),
                                )
                            }
                        } catch (t: Throwable) {
                            Log.w(TAG, "readPathOrUri failed for '$path': ${t.message}")
                            runOnUiThread {
                                result.error(
                                    "READ_FAILED",
                                    t.message ?: "Unable to read this color preset file.",
                                    null,
                                )
                            }
                        }
                    }, "CreatorLensCubeRead").start()
                }

                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == SAF_PICK_CUBE_REQUEST) {
            val pending = pendingCubePickerResult
            pendingCubePickerResult = null
            if (pending == null) return

            val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
            if (uri == null) {
                pending.success(null)
                return
            }

            Thread({
                try {
                    val doc = SafDocumentHelper.readContentUri(contentResolver, uri)
                    runOnUiThread {
                        pending.success(
                            mapOf(
                                "displayName" to doc.displayName,
                                "uri" to doc.uri,
                                "content" to doc.content,
                                "sizeBytes" to doc.sizeBytes,
                            ),
                        )
                    }
                } catch (t: Throwable) {
                    Log.w(TAG, "SAF URI read failed for $uri: ${t.message}")
                    runOnUiThread {
                        pending.error(
                            "READ_FAILED",
                            t.message ?: "Unable to read the selected color preset file.",
                            null,
                        )
                    }
                }
            }, "CreatorLensSafRead").start()
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (keyCode == KeyEvent.KEYCODE_VOLUME_UP ||
            keyCode == KeyEvent.KEYCODE_VOLUME_DOWN ||
            keyCode == KeyEvent.KEYCODE_CAMERA
        ) {
            pigeonApiImpl?.emitHardwareShutterPressed()
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        val handled = pigeonApiImpl?.onRequestPermissionsResult(
            requestCode = requestCode,
            permissions = permissions,
            grantResults = grantResults,
        ) ?: false
        if (!handled) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    override fun onDestroy() {
        pendingCubePickerResult = null
        pigeonApiImpl?.dispose()
        pigeonApiImpl = null
        flutterEngine?.dartExecutor?.binaryMessenger?.let { messenger ->
            CameraHostApi.setUp(messenger, null)
        }
        super.onDestroy()
    }

    companion object {
        private const val TAG = "CreatorLensDocPicker"
        private const val DOCUMENT_PICKER_CHANNEL = "com.creatorlens.app/document_picker"
        private const val SAF_PICK_CUBE_REQUEST = 4302
    }
}
