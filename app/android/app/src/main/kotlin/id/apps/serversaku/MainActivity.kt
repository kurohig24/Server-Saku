package id.apps.serversaku

import android.content.Intent
import android.os.Build
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

class MainActivity : FlutterActivity() {
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeech: String? = null

    private fun speak(text: String) {
        val engine = tts
        if (engine == null) {
            pendingSpeech = text
            tts = TextToSpeech(this) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    ttsReady = true
                    val language = Locale("id", "ID")
                    val available = tts?.isLanguageAvailable(language) ?: -1
                    tts?.language =
                        if (available >= TextToSpeech.LANG_AVAILABLE) language else Locale.US
                    tts?.setSpeechRate(0.95f)
                    pendingSpeech?.let {
                        tts?.speak(it, TextToSpeech.QUEUE_FLUSH, null, "serversaku")
                    }
                    pendingSpeech = null
                }
            }
            return
        }
        if (!ttsReady) {
            pendingSpeech = text
            return
        }
        engine.stop()
        engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "serversaku")
    }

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
                "speak" -> {
                    val text = call.argument<String>("text")?.trim().orEmpty()
                    if (text.isEmpty()) {
                        result.success(null)
                    } else {
                        speak(text)
                        result.success(null)
                    }
                }
                "stopSpeak" -> {
                    pendingSpeech = null
                    tts?.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        pendingSpeech = null
        tts?.stop()
        tts?.shutdown()
        tts = null
        super.onDestroy()
    }
}
