package io.github.schtibal.satchel

import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// A fragment activity, for the prompt of local_auth.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel =
            MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                "io.github.schtibal.satchel/privacy",
            )
        channel.setMethodCallHandler { call, result ->
            val hide = call.arguments as? Boolean
            when {
                call.method == "hideContent" && hide != null -> {
                    hideContent(hide)
                    result.success(null)
                }
                call.method == "sharesScreen" -> result.success(isInMultiWindowMode)
                else -> result.notImplemented()
            }
        }
    }

    // Keeps the content out of the app switcher.
    private fun hideContent(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hide)
        } else if (hide) {
            // Also prevents screenshots, for want of anything else.
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
