package com.ironlog.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager

/**
 * Hardware RTC alarm receiver that wakes Samsung One UI / Doze CPU sleep
 * when a background rest countdown finishes, acquiring a short handoff wake
 * lock until [RestCuePlayer] takes over audio/vibration playback.
 */
class RestTimerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent?.action != RestTimerForegroundService.ACTION_ALARM_FIRED) return

        val appContext = context.applicationContext
        val generation = intent.getLongExtra(RestTimerForegroundService.EXTRA_GENERATION, -1L)
        val endTimeEpochMs =
            intent.getLongExtra(RestTimerForegroundService.EXTRA_END_TIME_EPOCH_MS, 0L)
        val alertMode =
            intent.getStringExtra(RestTimerForegroundService.EXTRA_ALERT_MODE) ?: "headphoneOnly"
        val vibrate = intent.getBooleanExtra(RestTimerForegroundService.EXTRA_VIBRATE, true)

        val wakeLock = try {
            val pm = appContext.getSystemService(Context.POWER_SERVICE) as? PowerManager
            pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "IronLog:RestAlarmWake")?.apply {
                setReferenceCounted(false)
                acquire(6_000L)
            }
        } catch (_: Exception) {
            null
        }

        try {
            RestTimerForegroundService.onAlarmFired(
                context = appContext,
                generation = generation,
                endTimeEpochMs = endTimeEpochMs,
                alertMode = alertMode,
                vibrate = vibrate,
            )
        } finally {
            try {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            } catch (_: Exception) {
            }
        }
    }
}
