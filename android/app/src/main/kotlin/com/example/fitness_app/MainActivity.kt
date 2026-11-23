package com.example.fitness_app

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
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
                "export" -> {
                    try {
                        val args = call.arguments as? Map<*, *>
                        val data = args?.get("data") as? String ?: ""
                        val name = args?.get("name") as? String ?: "tvoytrener-log.json"
                        val saved = saveToDownloads(name, data)
                        if (saved == null) {
                            result.error("export_failed", "не удалось сохранить файл", null)
                        } else {
                            result.success(saved)
                        }
                    } catch (e: Exception) {
                        result.error("export_failed", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /// Сохраняет JSON в «Загрузки» через MediaStore (API 29+), без
    /// сторонних плагинов и без разрешений. На старых API — во внешнюю
    /// папку приложения, чтобы не ломать minSdk 24.
    private fun saveToDownloads(name: String, data: String): String? {
        val bytes = data.toByteArray(Charsets.UTF_8)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, "application/json")
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    Environment.DIRECTORY_DOWNLOADS + "/TvoyTrener",
                )
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: return null
            resolver.openOutputStream(uri)?.use { it.write(bytes) } ?: return null
            "Загрузки/TvoyTrener/$name"
        } else {
            val dir = File(getExternalFilesDir(null), "exports").apply { mkdirs() }
            val target = File(dir, name)
            target.writeBytes(bytes)
            target.absolutePath
        }
    }
}
