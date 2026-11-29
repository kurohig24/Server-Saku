package id.apps.serversaku

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "id.apps.serversaku/platform"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "startForeground" -> {
                    val intent = Intent(this, ServerSakuService::class.java)
                        .setAction(ServerSakuService.ACTION_START)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }
                "stopForeground" -> {
                    stopService(Intent(this, ServerSakuService::class.java))
                    result.success(null)
                }
                "systemAccent" -> {
                    var color: Int? = null
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val id = resources.getIdentifier(
                            "system_accent1_500",
                            "color",
                            "android"
                        )
                        if (id != 0) color = getColor(id)
                    }
                    result.success(color)
                }
                "updateWidget" -> {
                    @Suppress("UNCHECKED_CAST")
                    val data = call.arguments as? Map<String, Any?> ?: emptyMap()
                    ServerSakuWidget.update(this, data)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
