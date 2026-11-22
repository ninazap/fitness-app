package com.example.fitness_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "tvoytrener/store"
    private val fileName = "state.json"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            val file = File(filesDir, fileName)
            when (call.method) {
                "load" -> result.success(if (file.exists()) file.readText(Charsets.UTF_8) else null)
                "save" -> {
                    try {
                        val data = call.arguments as? String ?: ""
                        val tmp = File(filesDir, "$fileName.tmp")
                        tmp.writeText(data, Charsets.UTF_8)
                        if (file.exists()) file.delete()
                        tmp.renameTo(file)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("save_failed", e.message, null)
                    }
                }
                "clear" -> {
                    if (file.exists()) file.delete()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}
