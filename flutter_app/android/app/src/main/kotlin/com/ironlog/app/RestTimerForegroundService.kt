package com.ironlog.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import java.util.Locale

/**
 * Foreground countdown service active only while a rest timer is running.
 *
 * Uses a silent `IMPORTANCE_LOW` notification channel (`rest_timer_silent`) so
 * the notification itself never plays through the speaker, and delegates end-of-rest
 * audio/haptics to [RestCuePlayer] before calling `stopSelf()`.
 */
class RestTimerForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var lastDisplayedSeconds: Int = -1

    private val tickRunnable = object : Runnable {
        override fun run() {
            val endTimeEpochMs: Long
            val alertMode: String
            val vibrate: Boolean
            synchronized(stateLock) {
                if (!isActive) {
                    stopForegroundAndSelf()
                    return
                }
                endTimeEpochMs = activeEndTimeEpochMs
                alertMode = activeAlertMode
                vibrate = activeVibrate
            }

            val remainingMs = endTimeEpochMs - System.currentTimeMillis()
            if (remainingMs <= 0L) {
                completeAndStop(endTimeEpochMs, alertMode, vibrate)
                return
            }

            val remainingSeconds = ((remainingMs + 999L) / 1000L).toInt()
            if (remainingSeconds != lastDisplayedSeconds) {
                lastDisplayedSeconds = remainingSeconds
                updateNotification(remainingSeconds)
            }

            val nextDelayMs = if (remainingMs <= 1000L) {
                remainingMs
            } else {
                ((remainingMs - 1L) % 1000L) + 10L
            }
            handler.postDelayed(this, nextDelayMs)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureSilentChannel()

        if (intent == null) {
            synchronized(stateLock) {
                isActive = false
            }
            stopSelf()
            return START_NOT_STICKY
        }

        val generation = intent.getLongExtra(EXTRA_GENERATION, -1L)
        val endTimeEpochMs = intent.getLongExtra(EXTRA_END_TIME_EPOCH_MS, 0L)
        val alertMode = intent.getStringExtra(EXTRA_ALERT_MODE) ?: DEFAULT_ALERT_MODE
        val vibrate = intent.getBooleanExtra(EXTRA_VIBRATE, true)

        val cancelledBeforeStart = synchronized(stateLock) {
            generation != activeGeneration
        }
        if (cancelledBeforeStart || endTimeEpochMs <= 0L) {
            startForegroundCompat(buildNotification(0))
            if (endTimeEpochMs <= 0L) {
                synchronized(stateLock) {
                    isActive = false
                }
            }
            stopForegroundAndSelf()
            return START_NOT_STICKY
        }

        synchronized(stateLock) {
            isActive = true
            activeEndTimeEpochMs = endTimeEpochMs
            activeAlertMode = alertMode
            activeVibrate = vibrate
            if (cuePlayedForEndTimeEpochMs == endTimeEpochMs) {
                cuePlayedForEndTimeEpochMs = 0L
            }
        }

        val remainingMs = endTimeEpochMs - System.currentTimeMillis()
        if (remainingMs <= 0L) {
            startForegroundCompat(buildNotification(0))
            completeAndStop(endTimeEpochMs, alertMode, vibrate)
            return START_NOT_STICKY
        }

        val remainingSeconds = ((remainingMs + 999L) / 1000L).toInt()
        lastDisplayedSeconds = remainingSeconds
        startForegroundCompat(buildNotification(remainingSeconds))

        handler.removeCallbacks(tickRunnable)
        handler.post(tickRunnable)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        synchronized(stateLock) {
            isActive = false
        }
        super.onDestroy()
    }

    private fun completeAndStop(
        endTimeEpochMs: Long,
        alertMode: String,
        vibrate: Boolean,
    ) {
        val shouldPlayCue: Boolean
        synchronized(stateLock) {
            shouldPlayCue = cuePlayedForEndTimeEpochMs != endTimeEpochMs
            if (shouldPlayCue) {
                cuePlayedForEndTimeEpochMs = endTimeEpochMs
            }
            isActive = false
        }
        if (shouldPlayCue) {
            RestCuePlayer.playCue(applicationContext, alertMode, vibrate)
        }
        stopForegroundAndSelf()
    }

    private fun startForegroundCompat(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun stopForegroundAndSelf() {
        handler.removeCallbacksAndMessages(null)
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun ensureSilentChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return

        val channel = NotificationChannel(
            CHANNEL_ID,
            "组间休息计时",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "组间休息进行中提示（静音常驻，提示音通过媒体通道播放）"
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun updateNotification(remainingSeconds: Int) {
        val manager = getSystemService(NotificationManager::class.java) ?: return
        try {
            manager.notify(NOTIFICATION_ID, buildNotification(remainingSeconds))
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS denied on Android 13+; foreground service remains active.
        }
    }

    private fun buildNotification(remainingSeconds: Int): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val minutes = remainingSeconds / 60
        val seconds = remainingSeconds % 60
        val formattedTime = String.format(Locale.US, "%02d:%02d", minutes, seconds)

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("组间休息倒计时")
            .setContentText("剩余 $formattedTime")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setSound(null)
            .setVibrate(null)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setContentIntent(contentIntent)
            .build()
    }

    companion object {
        const val CHANNEL_ID = "rest_timer_silent"
        private const val NOTIFICATION_ID = 4102
        private const val ACTION_START = "com.ironlog.app.action.REST_TIMER_START"
        private const val ACTION_UPDATE = "com.ironlog.app.action.REST_TIMER_UPDATE"
        private const val EXTRA_GENERATION = "generation"
        private const val EXTRA_END_TIME_EPOCH_MS = "endTimeEpochMs"
        private const val EXTRA_ALERT_MODE = "alertMode"
        private const val EXTRA_VIBRATE = "vibrate"
        private const val DEFAULT_ALERT_MODE = "headphoneOnly"
        private const val COMPLETION_GRACE_WINDOW_MS = 3000L

        private val stateLock = Any()

        private var activeGeneration: Long = 0L

        @Volatile
        private var isActive: Boolean = false

        @Volatile
        private var activeEndTimeEpochMs: Long = 0L

        @Volatile
        private var activeAlertMode: String = DEFAULT_ALERT_MODE

        @Volatile
        private var activeVibrate: Boolean = true

        @Volatile
        private var cuePlayedForEndTimeEpochMs: Long = 0L

        fun startOrUpdate(
            context: Context,
            endTimeEpochMs: Long,
            alertMode: String,
            vibrate: Boolean,
            isUpdate: Boolean,
        ): Boolean {
            val appContext = context.applicationContext
            val generation = synchronized(stateLock) {
                activeGeneration += 1L
                activeGeneration
            }
            val intent = Intent(appContext, RestTimerForegroundService::class.java).apply {
                action = if (isUpdate) ACTION_UPDATE else ACTION_START
                putExtra(EXTRA_GENERATION, generation)
                putExtra(EXTRA_END_TIME_EPOCH_MS, endTimeEpochMs)
                putExtra(EXTRA_ALERT_MODE, alertMode)
                putExtra(EXTRA_VIBRATE, vibrate)
            }
            return try {
                ContextCompat.startForegroundService(appContext, intent)
                true
            } catch (_: Exception) {
                false
            }
        }

        /**
         * Stops the countdown service. If Dart ticked within [COMPLETION_GRACE_WINDOW_MS]
         * right after `activeEndTimeEpochMs` before the service's own Handler fired, plays
         * the cue once here so foreground completion never misses or duplicates audio.
         */
        fun cancel(context: Context) {
            val appContext = context.applicationContext
            var cueModeToPlay: String? = null
            var cueVibrateToPlay = false

            synchronized(stateLock) {
                val now = System.currentTimeMillis()
                val reachedNaturalEnd = isActive &&
                    activeEndTimeEpochMs > 0L &&
                    now >= activeEndTimeEpochMs &&
                    (now - activeEndTimeEpochMs) <= COMPLETION_GRACE_WINDOW_MS &&
                    cuePlayedForEndTimeEpochMs != activeEndTimeEpochMs
                if (reachedNaturalEnd) {
                    cuePlayedForEndTimeEpochMs = activeEndTimeEpochMs
                    cueModeToPlay = activeAlertMode
                    cueVibrateToPlay = activeVibrate
                }
                activeGeneration += 1L
                isActive = false
            }

            cueModeToPlay?.let { mode ->
                RestCuePlayer.playCue(appContext, mode, cueVibrateToPlay)
            }

            try {
                appContext.stopService(Intent(appContext, RestTimerForegroundService::class.java))
            } catch (_: Exception) {
                // Ignore if service was not running.
            }
        }
    }
}
