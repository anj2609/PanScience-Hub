package ai.panscience.panscience_hub

import android.webkit.CookieManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Writes WebView cookies to disk so web-app logins survive restarts.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "panscience_hub/session")
            .setMethodCallHandler { call, result ->
                if (call.method == "persist") {
                    CookieManager.getInstance().flush()
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onPause() {
        CookieManager.getInstance().flush()
        super.onPause()
    }
}
