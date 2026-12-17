package com.ironlog.app

import android.app.AlarmManager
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
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Foreground countdown service active while a rest timer is running or flushing
 * its completion cue.
 *
 * Combines:
 * 1. SystemUI-driven live countdown chronometer (`setUsesChronometer` +
 *    `setChronometerCountDown`) so the notification never freezes in background.
 * 2. `AlarmManager.setAlarmClock` (or `setAndAllowWhileIdle` + fallback partial
 *    wake lock when `SCHEDULE_EXACT_ALARM` is not granted) so One UI / Doze deep
 *    sleep reliably wakes the CPU at `endTimeEpochMs`.
 * 3. Playback-completion lifecycle retention so the foreground `mediaPlayback`
 *    service stays alive until [RestCuePlayer] finishes flushing Bluetooth audio.
 */
class RestTimerForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var serviceGeneration: Long = -1L

    private val completionRunnable = Runnable {
        val gen: Long
        val endTimeEpochMs: Long
        val alertMode: String
        val vibrate: Boolean
        synchronized(stateLock) {
            if (!isActive) return@Runnable
            gen = activeGeneration
            endTimeEpochMs = activeEndTimeEpochMs
            alertMode = activeAlertMode
            vibrate = activeVibrate
        }
        if (System.currentTimeMillis() >= endTimeEpochMs) {
            completeAndStop(gen, endTimeEpochMs, alertMode, vibrate)
        } else {
            val remaining = (endTimeEpochMs - System.currentTimeMillis()).coerceAtLeast(10L)
            handler.postDelayed(completionRunnableRef(), remaining)
        }
    }

    private fun completionRunnableRef(): Runnable = completionRunnable

    private val safetyStopRunnable = Runnable {
        finishStopAfterPlayback(serviceGeneration)
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureSilentChannel()

        if (intent == null) {
            synchronized(stateLock) {
                isActive = false
                isCompletingPlayback = false
                if (activeInstance === this) {
                    activeInstance = null
                }
            }
            stopForegroundAndSelf()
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
            startForegroundCompat(buildNotification(System.currentTimeMillis()))
            if (endTimeEpochMs <= 0L) {
                synchronized(stateLock) {
                    isActive = false
                    isCompletingPlayback = false
                }
            }
            stopForegroundAndSelf()
            return START_NOT_STICKY
        }

        serviceGeneration = generation
        synchronized(stateLock) {
            activeInstance = this
            isActive = true
            isCompletingPlayback = false
            activeEndTimeEpochMs = endTimeEpochMs
            activeAlertMode = alertMode
            activeVibrate = vibrate
            if (cuePlayedForEndTimeEpochMs == endTimeEpochMs) {
                cuePlayedForEndTimeEpochMs = 0L
            }
        }

        handler.removeCallbacksAndMessages(null)

        val remainingMs = endTimeEpochMs - System.currentTimeMillis()
        if (remainingMs <= 0L) {
            startForegroundCompat(buildNotification(endTimeEpochMs))
            completeAndStop(generation, endTimeEpochMs, alertMode, vibrate)
            return START_NOT_STICKY
        }

        startForegroundCompat(buildNotification(endTimeEpochMs))
        handler.postDelayed(completionRunnable, remainingMs)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        synchronized(stateLock) {
            if (activeInstance === this) {
                activeInstance = null
            }
            isActive = false
            isCompletingPlayback = false
        }
        super.onDestroy()
    }

    fun completeAndStop(
        generation: Long,
        endTimeEpochMs: Long,
        alertMode: String,
        vibrate: Boolean,
    ) {
        handler.removeCallbacks(completionRunnable)
        cancelWakeAlarm(applicationContext)
        releaseFallbackWakeLock()

        val shouldPlayCue: Boolean
        synchronized(stateLock) {
            if (generation != activeGeneration && cuePlayedForEndTimeEpochMs == endTimeEpochMs) {
                return
            }
            shouldPlayCue = cuePlayedForEndTimeEpochMs != endTimeEpochMs
            if (shouldPlayCue) {
                cuePlayedForEndTimeEpochMs = endTimeEpochMs
            }
            isActive = false
            isCompletingPlayback = true
            serviceGeneration = generation
        }

        if (shouldPlayCue) {
            handler.removeCallbacks(safetyStopRunnable)
            handler.postDelayed(safetyStopRunnable, PLAYBACK_STOP_SAFETY_MS)
            RestCuePlayer.playCue(applicationContext, alertMode, vibrate) {
                finishStopAfterPlayback(generation)
            }
        } else {
            finishStopAfterPlayback(generation)
        }
    }

    private fun finishStopAfterPlayback(expectedGeneration: Long) {
        handler.removeCallbacks(safetyStopRunnable)
        synchronized(stateLock) {
            if (isActive && activeGeneration != expectedGeneration) {
                isCompletingPlayback = false
                return
            }
            isCompletingPlayback = false
            if (activeInstance === this) {
                activeInstance = null
            }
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

    private fun buildNotification(endTimeEpochMs: Long): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val endClockText = SimpleDateFormat("HH:mm:ss", Locale.getDefault())
            .format(Date(endTimeEpochMs))

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("组间休息倒计时")
            .setContentText("预计 $endClockText 结束")
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setShowWhen(true)
            .setWhen(endTimeEpochMs)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setSound(null)
            .setVibrate(null)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_STOPWATCH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(contentIntent)
            .build()
    }

    companion object {
        const val CHANNEL_ID = "rest_timer_silent"
        const val ACTION_ALARM_FIRED = "com.ironlog.app.action.REST_TIMER_ALARM_FIRED"
        const val EXTRA_GENERATION = "generation"
        const val EXTRA_END_TIME_EPOCH_MS = "endTimeEpochMs"
        const val EXTRA_ALERT_MODE = "alertMode"
        const val EXTRA_VIBRATE = "vibrate"

        private const val NOTIFICATION_ID = 4102
        private const val ALARM_REQUEST_CODE = 4103
        private const val SHOW_INTENT_REQUEST_CODE = 4104
        private const val ACTION_START = "com.ironlog.app.action.REST_TIMER_START"
        private const val ACTION_UPDATE = "com.ironlog.app.action.REST_TIMER_UPDATE"
        private const val DEFAULT_ALERT_MODE = "headphoneOnly"
        private const val COMPLETION_GRACE_WINDOW_MS = 3_000L
        private const val PLAYBACK_STOP_SAFETY_MS = 3_500L
        private const val MAX_FALLBACK_WAKELOCK_MS = 610_000L

        private val stateLock = Any()

        private var activeGeneration: Long = 0L
        private var activeInstance: RestTimerForegroundService? = null
        private var fallbackWakeLock: PowerManager.WakeLock? = null

        @Volatile
        private var isActive: Boolean = false

        @Volatile
        private var isCompletingPlayback: Boolean = false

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
                isCompletingPlayback = false
                isActive = true
                activeEndTimeEpochMs = endTimeEpochMs
                activeAlertMode = alertMode
                activeVibrate = vibrate
                if (cuePlayedForEndTimeEpochMs == endTimeEpochMs) {
                    cuePlayedForEndTimeEpochMs = 0L
                }
                activeGeneration
            }

            scheduleWakeAlarm(appContext, generation, endTimeEpochMs, alertMode, vibrate)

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

        fun onAlarmFired(
            context: Context,
            generation: Long,
            endTimeEpochMs: Long,
            alertMode: String,
            vibrate: Boolean,
        ) {
            val appContext = context.applicationContext
            releaseFallbackWakeLock()

            val instance: RestTimerForegroundService?
            val shouldHandle: Boolean
            var playDirectlyMode: String? = null
            var playDirectlyVibrate = false

            synchronized(stateLock) {
                val matchesGeneration = generation == activeGeneration
                val alreadyPlayed = cuePlayedForEndTimeEpochMs == endTimeEpochMs
                shouldHandle = matchesGeneration && !alreadyPlayed && endTimeEpochMs > 0L
                instance = activeInstance
                if (shouldHandle && instance == null) {
                    cuePlayedForEndTimeEpochMs = endTimeEpochMs
                    isActive = false
                    isCompletingPlayback = false
                    playDirectlyMode = alertMode
                    playDirectlyVibrate = vibrate
                }
            }

            if (!shouldHandle) return

            if (instance != null) {
                if (Looper.myLooper() == Looper.getMainLooper()) {
                    instance.completeAndStop(generation, endTimeEpochMs, alertMode, vibrate)
                } else {
                    Handler(Looper.getMainLooper()).post {
                        instance.completeAndStop(generation, endTimeEpochMs, alertMode, vibrate)
                    }
                }
            } else {
                playDirectlyMode?.let { mode ->
                    RestCuePlayer.playCue(appContext, mode, playDirectlyVibrate)
                }
            }
        }

        /**
         * Stops the countdown service. Preserves active playback completion if
         * natural expiration already started flushing Bluetooth audio; otherwise
         * plays the cue once at the boundary or cancels immediately on skip/pause.
         */
        fun cancel(context: Context) {
            val appContext = context.applicationContext
            cancelWakeAlarm(appContext)
            releaseFallbackWakeLock()

            var cueModeToPlay: String? = null
            var cueVibrateToPlay = false
            var keepServiceForPlayback = false

            synchronized(stateLock) {
                val now = System.currentTimeMillis()
                val withinGrace = activeEndTimeEpochMs > 0L &&
                    now >= activeEndTimeEpochMs &&
                    (now - activeEndTimeEpochMs) <= COMPLETION_GRACE_WINDOW_MS

                if (isCompletingPlayback && withinGrace) {
                    keepServiceForPlayback = true
                } else {
                    val reachedNaturalEnd = isActive &&
                        withinGrace &&
                        cuePlayedForEndTimeEpochMs != activeEndTimeEpochMs
                    if (reachedNaturalEnd) {
                        cuePlayedForEndTimeEpochMs = activeEndTimeEpochMs
                        cueModeToPlay = activeAlertMode
                        cueVibrateToPlay = activeVibrate
                    }
                    activeGeneration += 1L
                    isActive = false
                    isCompletingPlayback = false
                }
            }

            if (keepServiceForPlayback) {
                return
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

        private fun scheduleWakeAlarm(
            appContext: Context,
            generation: Long,
            endTimeEpochMs: Long,
            alertMode: String,
            vibrate: Boolean,
        ) {
            releaseFallbackWakeLock()
            val alarmManager =
                appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val pendingIntent = buildAlarmPendingIntent(
                appContext = appContext,
                generation = generation,
                endTimeEpochMs = endTimeEpochMs,
                alertMode = alertMode,
                vibrate = vibrate,
            )

            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                alarmManager.canScheduleExactAlarms()

            if (canExact) {
                val showIntent = PendingIntent.getActivity(
                    appContext,
                    SHOW_INTENT_REQUEST_CODE,
                    Intent(appContext, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    },
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                )
                try {
                    alarmManager.setAlarmClock(
                        AlarmManager.AlarmClockInfo(endTimeEpochMs, showIntent),
                        pendingIntent,
                    )
                    return
                } catch (_: SecurityException) {
                    // Fall through to inexact allow-while-idle + fallback wake lock.
                }
            }

            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        endTimeEpochMs,
                        pendingIntent,
                    )
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, endTimeEpochMs, pendingIntent)
                }
            } catch (_: Exception) {
            }

            val remainingMs = (endTimeEpochMs - System.currentTimeMillis()).coerceAtLeast(1_000L)
            val lockTimeoutMs = (remainingMs + 5_000L).coerceAtMost(MAX_FALLBACK_WAKELOCK_MS)
            acquireFallbackWakeLock(appContext, lockTimeoutMs)
        }

        private fun cancelWakeAlarm(appContext: Context) {
            val alarmManager =
                appContext.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
            val intent = Intent(appContext, RestTimerAlarmReceiver::class.java).apply {
                action = ACTION_ALARM_FIRED
            }
            val existing = PendingIntent.getBroadcast(
                appContext,
                ALARM_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE,
            )
            if (existing != null) {
                try {
                    alarmManager.cancel(existing)
                } catch (_: Exception) {
                }
                existing.cancel()
            }
        }

        private fun buildAlarmPendingIntent(
            appContext: Context,
            generation: Long,
            endTimeEpochMs: Long,
            alertMode: String,
            vibrate: Boolean,
        ): PendingIntent {
            val intent = Intent(appContext, RestTimerAlarmReceiver::class.java).apply {
                action = ACTION_ALARM_FIRED
                putExtra(EXTRA_GENERATION, generation)
                putExtra(EXTRA_END_TIME_EPOCH_MS, endTimeEpochMs)
                putExtra(EXTRA_ALERT_MODE, alertMode)
                putExtra(EXTRA_VIBRATE, vibrate)
            }
            return PendingIntent.getBroadcast(
                appContext,
                ALARM_REQUEST_CODE,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun acquireFallbackWakeLock(appContext: Context, timeoutMs: Long) {
            synchronized(stateLock) {
                try {
                    fallbackWakeLock?.let {
                        if (it.isHeld) it.release()
                    }
                    val pm =
                        appContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
                            ?: return
                    fallbackWakeLock = pm.newWakeLock(
                        PowerManager.PARTIAL_WAKE_LOCK,
                        "IronLog:RestFallbackWake",
                    ).apply {
                        setReferenceCounted(false)
                        acquire(timeoutMs)
                    }
                } catch (_: Exception) {
                    fallbackWakeLock = null
                }
            }
        }

        private fun releaseFallbackWakeLock() {
            synchronized(stateLock) {
                val lock = fallbackWakeLock
                fallbackWakeLock = null
                if (lock != null) {
                    try {
                        if (lock.isHeld) {
                            lock.release()
                        }
                    } catch (_: Exception) {
                    }
                }
            }
        }
    }
}
