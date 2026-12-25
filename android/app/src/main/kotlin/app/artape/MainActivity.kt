package app.artape

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import com.google.ar.core.ArCoreApk
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

private const val CAMERA_REQUEST = 4101
private const val ASKED_KEY = "cameraAsked"

class MainActivity : FlutterActivity() {
    private var permissionResult: MethodChannel.Result? = null
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        flutterEngine.platformViewsController.registry
            .registerViewFactory("app.artape/ar_view", ArViewFactory(this, messenger))
        MethodChannel(messenger, "app.artape/ar").setMethodCallHandler { call, result ->
            when (call.method) {
                "support" -> support(result, 25)
                "permission" -> result.success(permissionName())
                "requestPermission" -> requestCamera(result)
                "install" -> {
                    try {
                        ArCoreApk.getInstance().requestInstall(this, true)
                    } catch (e: Exception) {
                        android.util.Log.w("artape", "ARCore install failed", e)
                    }
                    result.success(null)
                }
                "openSettings" -> {
                    startActivity(
                        Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null),
                        ),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun support(result: MethodChannel.Result, attempts: Int) {
        val availability = ArCoreApk.getInstance().checkAvailability(this)
        // The first answer may still be pending while ARCore looks the device up.
        if (availability.isTransient && attempts > 0) {
            main.postDelayed({ support(result, attempts - 1) }, 200)
            return
        }
        result.success(
            when (availability) {
                ArCoreApk.Availability.SUPPORTED_INSTALLED -> "supported"
                ArCoreApk.Availability.SUPPORTED_APK_TOO_OLD,
                ArCoreApk.Availability.SUPPORTED_NOT_INSTALLED,
                -> "needsInstall"
                else -> "unsupported"
            },
        )
    }

    private fun permissionName(): String {
        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            return "granted"
        }
        val asked = getPreferences(Context.MODE_PRIVATE).getBoolean(ASKED_KEY, false)
        // After "don't ask again" the system dialog no longer appears.
        return if (!asked || shouldShowRequestPermissionRationale(Manifest.permission.CAMERA)) {
            "undetermined"
        } else {
            "denied"
        }
    }

    private fun requestCamera(result: MethodChannel.Result) {
        if (permissionResult != null) {
            result.success(permissionName())
            return
        }
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.CAMERA), CAMERA_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != CAMERA_REQUEST) return
        // An empty result means the dialog was interrupted, not answered.
        if (grantResults.isNotEmpty()) {
            getPreferences(Context.MODE_PRIVATE).edit().putBoolean(ASKED_KEY, true).apply()
        }
        permissionResult?.success(permissionName())
        permissionResult = null
    }
}
