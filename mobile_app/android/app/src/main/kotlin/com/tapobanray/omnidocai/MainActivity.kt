package com.tapobanray.omnidocai

import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val AUDIO_CONVERTER_CHANNEL = "com.tapobanray.omnidocai/audio_converter"
    }

    private val converterExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CONVERTER_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "convertToWav16k") {
                    val inputPath = call.argument<String>("inputPath")
                    val outputPath = call.argument<String>("outputPath")
                    if (inputPath.isNullOrBlank() || outputPath.isNullOrBlank()) {
                        result.error(
                            "INVALID_ARGS",
                            "Both inputPath and outputPath are required",
                            null
                        )
                        return@setMethodCallHandler
                    }

                    converterExecutor.execute {
                        try {
                            AudioConverter.convertToWav16k(inputPath, outputPath)
                            mainHandler.post { result.success(outputPath) }
                        } catch (t: Throwable) {
                            mainHandler.post {
                                result.error(
                                    "AUDIO_CONVERSION_FAILED",
                                    t.message ?: "Failed to convert audio to 16kHz WAV",
                                    null
                                )
                            }
                        }
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        converterExecutor.shutdown()
        super.onDestroy()
    }
}
