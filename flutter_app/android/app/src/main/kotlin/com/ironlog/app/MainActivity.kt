package com.ironlog.app

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val storageChannel = "ironlog/storage"
    private val exportChannel = "ironlog/export"
    private val audioChannel = "ironlog/audio"

    private val reqCreateDocument = 4101
    private val reqOpenDocument = 4102
    private val maxImportBytes = 32 * 1024 * 1024

    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var pendingPickResult: MethodChannel.Result? = null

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
                when (call.method) {
                    "shareText" -> {
                        try {
                            val fileName = sanitizeFileName(
                                call.argument<String>("fileName"),
                                fallback = "ironlog-export.txt",
                            )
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
                    "saveTextFile" -> {
                        if (pendingSaveResult != null || pendingPickResult != null) {
                            result.success(
                                mapOf(
                                    "status" to "failed",
                                    "error" to "已有文件选择窗口正在打开",
                                ),
                            )
                            return@setMethodCallHandler
                        }
                        val fileName = sanitizeFileName(
                            call.argument<String>("fileName"),
                            fallback = "ironlog-backup.json",
                        )
                        val content = call.argument<String>("content") ?: ""
                        val mimeType = call.argument<String>("mimeType") ?: "application/json"
                        try {
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = mimeType
                                putExtra(Intent.EXTRA_TITLE, fileName)
                            }
                            pendingSaveResult = result
                            pendingSaveContent = content
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, reqCreateDocument)
                        } catch (_: ActivityNotFoundException) {
                            pendingSaveResult = null
                            pendingSaveContent = null
                            result.success(mapOf("status" to "unavailable"))
                        } catch (e: Exception) {
                            pendingSaveResult = null
                            pendingSaveContent = null
                            result.success(
                                mapOf(
                                    "status" to "failed",
                                    "error" to (e.message ?: "无法打开文件保存窗口"),
                                ),
                            )
                        }
                    }
                    "pickTextFile" -> {
                        if (pendingSaveResult != null || pendingPickResult != null) {
                            result.success(
                                mapOf(
                                    "status" to "failed",
                                    "error" to "已有文件选择窗口正在打开",
                                ),
                            )
                            return@setMethodCallHandler
                        }
                        val rawMimeTypes = call.argument<List<*>>("mimeTypes")
                            ?.filterIsInstance<String>()
                            ?.filter { it.isNotBlank() }
                        val mimeArray = if (!rawMimeTypes.isNullOrEmpty()) {
                            rawMimeTypes.toTypedArray()
                        } else {
                            arrayOf("application/json", "text/plain", "application/octet-stream")
                        }
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                                putExtra(Intent.EXTRA_MIME_TYPES, mimeArray)
                            }
                            pendingPickResult = result
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, reqOpenDocument)
                        } catch (_: ActivityNotFoundException) {
                            pendingPickResult = null
                            result.success(mapOf("status" to "unavailable"))
                        } catch (e: Exception) {
                            pendingPickResult = null
                            result.success(
                                mapOf(
                                    "status" to "failed",
                                    "error" to (e.message ?: "无法打开文件选择器"),
                                ),
                            )
                        }
                    }
                    else -> result.notImplemented()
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

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        when (requestCode) {
            reqCreateDocument -> {
                val callback = pendingSaveResult
                val content = pendingSaveContent
                pendingSaveResult = null
                pendingSaveContent = null
                if (callback == null) return
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null || content == null) {
                    callback.success(mapOf("status" to "cancelled"))
                    return
                }
                try {
                    val stream = contentResolver.openOutputStream(uri, "wt")
                        ?: throw IllegalStateException("无法打开目标文件写入流")
                    stream.use { it.write(content.toByteArray(Charsets.UTF_8)) }
                    val displayName = resolveDisplayName(uri)
                    callback.success(
                        mapOf(
                            "status" to "saved",
                            "fileName" to (displayName ?: ""),
                        ),
                    )
                } catch (e: Exception) {
                    callback.success(
                        mapOf(
                            "status" to "failed",
                            "error" to (e.message ?: "写入文件失败"),
                        ),
                    )
                }
            }
            reqOpenDocument -> {
                val callback = pendingPickResult
                pendingPickResult = null
                if (callback == null) return
                val uri = data?.data
                if (resultCode != Activity.RESULT_OK || uri == null) {
                    callback.success(mapOf("status" to "cancelled"))
                    return
                }
                try {
                    val stream = contentResolver.openInputStream(uri)
                        ?: throw IllegalStateException("无法打开所选文件")
                    val bytes = stream.use { input ->
                        val buffer = ByteArray(8192)
                        val out = ByteArrayOutputStream()
                        var total = 0
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            total += read
                            if (total > maxImportBytes) {
                                callback.success(
                                    mapOf(
                                        "status" to "failed",
                                        "error" to "文件超过 32 MB 限制",
                                    ),
                                )
                                return
                            }
                            out.write(buffer, 0, read)
                        }
                        out.toByteArray()
                    }
                    var text = bytes.toString(Charsets.UTF_8)
                    if (text.startsWith("\uFEFF")) {
                        text = text.substring(1)
                    }
                    val displayName = resolveDisplayName(uri)
                    callback.success(
                        mapOf(
                            "status" to "picked",
                            "content" to text,
                            "fileName" to (displayName ?: ""),
                        ),
                    )
                } catch (e: Exception) {
                    callback.success(
                        mapOf(
                            "status" to "failed",
                            "error" to (e.message ?: "读取文件失败"),
                        ),
                    )
                }
            }
            else -> super.onActivityResult(requestCode, resultCode, data)
        }
    }

    private fun resolveDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) cursor.getString(idx) else null
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun sanitizeFileName(raw: String?, fallback: String): String {
        val cleaned = (raw ?: fallback)
            .replace(Regex("[^A-Za-z0-9._-]"), "_")
            .trim('_')
        return if (cleaned.isEmpty()) fallback else cleaned
    }
}
