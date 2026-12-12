package com.ironlog.app

import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val storageChannel = "ironlog/storage"
    private val exportChannel = "ironlog/export"
    private val audioChannel = "ironlog/audio"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "getApplicationStoragePath") {
                    result.success(applicationContext.filesDir.absolutePath)
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, exportChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "shareText") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val fileName = (call.argument<String>("fileName") ?: "ironlog-export.txt")
                        .replace(Regex("[^A-Za-z0-9._-]"), "_")
                    val content = call.argument<String>("content") ?: ""
                    val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                    val exportFile = File(cacheDir, fileName)
                    exportFile.writeText(content, Charsets.UTF_8)
                    val uri = FileProvider.getUriForFile(
                        this,
                        "${applicationContext.packageName}.fileprovider",
                        exportFile,
                    )
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = mimeType
                        putExtra(Intent.EXTRA_STREAM, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(send, "分享训练备份"))
                    result.success(true)
                } catch (_: ActivityNotFoundException) {
                    result.success(false)
                } catch (_: Exception) {
                    result.success(false)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startRestTimer", "updateRestTimer" -> {
                        val endTimeEpochMs = call.argument<Number>("endTimeEpochMs")?.toLong()
                        if (endTimeEpochMs == null || endTimeEpochMs <= 0L) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val alertMode = call.argument<String>("alertMode") ?: "headphoneOnly"
                        val vibrate = call.argument<Boolean>("vibrate") ?: true
                        val started = RestTimerForegroundService.startOrUpdate(
                            context = applicationContext,
                            endTimeEpochMs = endTimeEpochMs,
                            alertMode = alertMode,
                            vibrate = vibrate,
                            isUpdate = call.method == "updateRestTimer",
                        )
                        result.success(started)
                    }
                    "cancelRestTimer" -> {
                        RestTimerForegroundService.cancel(applicationContext)
                        result.success(true)
                    }
                    "playPreviewCue" -> {
                        val alertMode = call.argument<String>("alertMode") ?: "headphoneOnly"
                        val vibrate = call.argument<Boolean>("vibrate") ?: true
                        RestCuePlayer.playCue(applicationContext, alertMode, vibrate)
                        result.success(true)
                    }
                    "isHeadsetConnected" -> {
                        result.success(RestCuePlayer.isHeadsetConnected(applicationContext))
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
