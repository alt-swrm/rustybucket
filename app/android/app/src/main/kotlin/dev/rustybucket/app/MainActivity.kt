package dev.rustybucket.app

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FragmentActivity is required by BiometricPrompt.
class MainActivity : FlutterFragmentActivity() {
    private var googleAuth: GoogleAuthChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Private data: no screenshots, screen recording or recent-apps preview.
        window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        BiometricChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        googleAuth = GoogleAuthChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        // A default device name for sync, e.g. "Google Pixel 7".
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "rustybucket/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "name" -> {
                    val maker = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
                    result.success(if (Build.MODEL.startsWith(maker, ignoreCase = true)) Build.MODEL else "$maker ${Build.MODEL}")
                }
                else -> result.notImplemented()
            }
        }
    }

    // Google's consent screen reports back here.
    @Suppress("OVERRIDE_DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (googleAuth?.onActivityResult(requestCode, resultCode, data) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }
}
