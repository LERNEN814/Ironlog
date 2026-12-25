package com.ironlog.app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.AlarmManager
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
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
    private val permissionsChannel = "ironlog/permissions"
    private val hapticsChannel = "ironlog/haptics"

    private val reqCreateDocument = 4101
    private val reqOpenDocument = 4102
    private val reqPostNotifications = 4103
    private val maxImportBytes = 32 * 1024 * 1024

    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingNotifPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            TalktoFitPlayerViewFactory.VIEW_TYPE,
            TalktoFitPlayerViewFactory(flutterEngine.dartExecutor.binaryMessenger),
        )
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
                    "saveImageToGallery" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName")
                            ?.trim()
                            ?.ifEmpty { "ironlog-workout.png" }
                            ?: "ironlog-workout.png"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(
                                mapOf(
                                    "status" to "failed",
                                    "error" to "图片数据为空",
                                ),
                            )
                            return@setMethodCallHandler
                        }
                        result.success(saveImageToSystemGallery(bytes, fileName))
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permissionsChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getPermissionStatus" -> result.success(buildPermissionStatusMap())
                    "requestNotificationPermission" -> {
                        val openSettingsFallback =
                            call.argument<Boolean>("openSettingsFallback") ?: true
                        handleRequestNotificationPermission(openSettingsFallback, result)
                    }
                    "openNotificationSettings" -> {
                        result.success(openNotificationSettingsScreen())
                    }
                    "openExactAlarmSettings" -> {
                        result.success(openExactAlarmSettingsScreen())
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        result.success(openBatteryOptimizationScreen())
                    }
                    "openAppDetailsSettings" -> {
                        result.success(openAppDetailsSettingsScreen())
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, hapticsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val type = call.argument<String>("type") ?: "lightClick"
                    result.success(playHapticWaveform(type))
                } else {
                    result.notImplemented()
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

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == reqPostNotifications) {
            val callback = pendingNotifPermissionResult
            pendingNotifPermissionResult = null
            if (callback != null) {
                val granted = areNotificationsGranted()
                if (!granted &&
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    !ActivityCompat.shouldShowRequestPermissionRationale(
                        this,
                        Manifest.permission.POST_NOTIFICATIONS,
                    )
                ) {
                    openNotificationSettingsScreen()
                }
                callback.success(granted)
                return
            }
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun areNotificationsGranted(): Boolean {
        val enabledInManager = NotificationManagerCompat.from(this).areNotificationsEnabled()
        if (!enabledInManager) return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun isExactAlarmGranted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return false
        return alarmManager.canScheduleExactAlarms()
    }

    private fun isBatteryOptimizationIgnored(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
        return powerManager.isIgnoringBatteryOptimizations(packageName)
    }

    private fun buildPermissionStatusMap(): Map<String, Any> = mapOf(
        "supported" to true,
        "notificationsGranted" to areNotificationsGranted(),
        "exactAlarmGranted" to isExactAlarmGranted(),
        "batteryOptimizationIgnored" to isBatteryOptimizationIgnored(),
        "isSamsung" to Build.MANUFACTURER.equals("samsung", ignoreCase = true),
        "sdkInt" to Build.VERSION.SDK_INT,
    )

    private fun handleRequestNotificationPermission(
        openSettingsFallback: Boolean,
        result: MethodChannel.Result,
    ) {
        if (areNotificationsGranted()) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            if (pendingNotifPermissionResult != null) {
                result.success(false)
                return
            }
            pendingNotifPermissionResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                reqPostNotifications,
            )
            return
        }
        if (openSettingsFallback) {
            openNotificationSettingsScreen()
        }
        result.success(areNotificationsGranted())
    }

    private fun openNotificationSettingsScreen(): Boolean {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
        }
        return startSettingsIntent(intent) || openAppDetailsSettingsScreen()
    }

    private fun openExactAlarmSettingsScreen(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val intent = Intent(
                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                Uri.parse("package:$packageName"),
            )
            if (startSettingsIntent(intent)) return true
        }
        return openAppDetailsSettingsScreen()
    }

    @SuppressLint("BatteryLife")
    private fun openBatteryOptimizationScreen(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val directIntent = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:$packageName"),
            )
            if (startSettingsIntent(directIntent)) return true

            val listIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            if (startSettingsIntent(listIntent)) return true
        }
        return openAppDetailsSettingsScreen()
    }

    private fun openAppDetailsSettingsScreen(): Boolean {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.parse("package:$packageName"),
        )
        return startSettingsIntent(intent)
    }

    private fun startSettingsIntent(intent: Intent): Boolean {
        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun saveImageToSystemGallery(
        bytes: ByteArray,
        fileName: String,
    ): Map<String, Any> {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(
                        MediaStore.Images.Media.RELATIVE_PATH,
                        "${Environment.DIRECTORY_PICTURES}/IronLog",
                    )
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    values,
                ) ?: throw IllegalStateException("无法创建相册图片记录")
                try {
                    val out = contentResolver.openOutputStream(uri)
                        ?: throw IllegalStateException("无法打开相册图片写入流")
                    out.use { it.write(bytes) }
                    values.clear()
                    values.put(MediaStore.Images.Media.IS_PENDING, 0)
                    contentResolver.update(uri, values, null, null)
                } catch (e: Exception) {
                    contentResolver.delete(uri, null, null)
                    throw e
                }
            } else {
                @Suppress("DEPRECATION")
                val picturesDir = File(
                    Environment.getExternalStoragePublicDirectory(
                        Environment.DIRECTORY_PICTURES,
                    ),
                    "IronLog",
                )
                picturesDir.mkdirs()
                val targetFile = File(picturesDir, fileName)
                targetFile.writeBytes(bytes)
                MediaScannerConnection.scanFile(
                    applicationContext,
                    arrayOf(targetFile.absolutePath),
                    arrayOf("image/png"),
                    null,
                )
            }
            mapOf("status" to "saved", "fileName" to fileName)
        } catch (e: Exception) {
            mapOf(
                "status" to "failed",
                "error" to (e.message ?: "保存到相册失败"),
            )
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

    private fun playHapticWaveform(type: String): Boolean {
        return try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                manager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return false

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val hasAmp = vibrator.hasAmplitudeControl()
                val effect = when (type) {
                    "selection" -> VibrationEffect.createOneShot(
                        12L,
                        if (hasAmp) 62 else VibrationEffect.DEFAULT_AMPLITUDE,
                    )
                    "pressStart" -> VibrationEffect.createOneShot(
                        16L,
                        if (hasAmp) 82 else VibrationEffect.DEFAULT_AMPLITUDE,
                    )
                    "heavyPressStart" -> VibrationEffect.createOneShot(
                        18L,
                        if (hasAmp) 118 else VibrationEffect.DEFAULT_AMPLITUDE,
                    )
                    "releaseAfterPress" -> {
                        val timings = longArrayOf(0, 28, 34, 42, 52, 64, 78, 92)
                        val amps = intArrayOf(0, 128, 110, 92, 72, 54, 36, 20)
                        if (hasAmp) {
                            VibrationEffect.createWaveform(timings, amps, -1)
                        } else {
                            VibrationEffect.createOneShot(24L, VibrationEffect.DEFAULT_AMPLITUDE)
                        }
                    }
                    "commit" -> {
                        val timings = longArrayOf(0, 22, 28, 16)
                        val amps = intArrayOf(0, 158, 0, 96)
                        if (hasAmp) {
                            VibrationEffect.createWaveform(timings, amps, -1)
                        } else {
                            VibrationEffect.createWaveform(timings, -1)
                        }
                    }
                    "prBreakthrough" -> {
                        val timings = longArrayOf(0, 20, 28, 22, 28, 32)
                        val amps = intArrayOf(0, 130, 0, 180, 0, 230)
                        if (hasAmp) {
                            VibrationEffect.createWaveform(timings, amps, -1)
                        } else {
                            VibrationEffect.createWaveform(timings, -1)
                        }
                    }
                    "dodge" -> {
                        val timings = longArrayOf(0, 8, 26, 7)
                        val amps = intArrayOf(0, 48, 0, 28)
                        if (hasAmp) {
                            VibrationEffect.createWaveform(timings, amps, -1)
                        } else {
                            VibrationEffect.createOneShot(10L, VibrationEffect.DEFAULT_AMPLITUDE)
                        }
                    }
                    "dodgeReturn" -> {
                        val timings = longArrayOf(0, 16, 30, 11)
                        val amps = intArrayOf(0, 112, 0, 66)
                        if (hasAmp) {
                            VibrationEffect.createWaveform(timings, amps, -1)
                        } else {
                            VibrationEffect.createOneShot(16L, VibrationEffect.DEFAULT_AMPLITUDE)
                        }
                    }
                    "error" -> {
                        val timings = longArrayOf(0, 24, 32, 24)
                        val amps = intArrayOf(0, 150, 0, 150)
                        if (hasAmp) {
                            VibrationEffect.createWaveform(timings, amps, -1)
                        } else {
                            VibrationEffect.createWaveform(timings, -1)
                        }
                    }
                    else -> VibrationEffect.createOneShot(
                        16L,
                        if (hasAmp) 76 else VibrationEffect.DEFAULT_AMPLITUDE,
                    )
                }
                vibrator.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(16L)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun sanitizeFileName(raw: String?, fallback: String): String {
        val cleaned = (raw ?: fallback)
            .replace(Regex("[^A-Za-z0-9._-]"), "_")
            .trim('_')
        return if (cleaned.isEmpty()) fallback else cleaned
    }
}
