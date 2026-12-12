package com.ironlog.app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Synthesizes and plays the IronLog rest-completion chime over `USAGE_MEDIA`
 * with transient ducking focus, gated on connected headsets in `headphoneOnly`
 * mode so cues never unexpectedly play through the phone speaker.
 */
object RestCuePlayer {
    private const val SAMPLE_RATE = 44100
    private const val NOTE_ONE_DURATION_MS = 200
    private const val NOTE_TWO_DURATION_MS = 250
    private const val TOTAL_DURATION_MS = NOTE_ONE_DURATION_MS + NOTE_TWO_DURATION_MS
    private const val FOCUS_RELEASE_DELAY_MS = 150L
    private const val NOTE_ONE_HZ = 880.0
    private const val NOTE_TWO_HZ = 1320.0
    private const val PEAK_AMPLITUDE = 0.40

    private val mainHandler = Handler(Looper.getMainLooper())
    private val playbackLock = Any()

    private var activeTrack: AudioTrack? = null
    private var activeAudioManager: AudioManager? = null
    private var activeFocusRequest: AudioFocusRequest? = null
    private var activeCleanupRunnable: Runnable? = null

    private val chimeSamples: ShortArray by lazy { synthesizeDualToneChime() }

    /**
     * Returns true when a Bluetooth, wired, USB, or BLE headset/hearing device
     * is currently attached as an audio output route.
     */
    fun isHeadsetConnected(context: Context): Boolean {
        val audioManager =
            context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                ?: return false
        val outputs = audioManager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        for (device in outputs) {
            when (device.type) {
                AudioDeviceInfo.TYPE_BLUETOOTH_A2DP,
                AudioDeviceInfo.TYPE_WIRED_HEADSET,
                AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> return true
                else -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        device.type == AudioDeviceInfo.TYPE_USB_HEADSET
                    ) {
                        return true
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                        device.type == AudioDeviceInfo.TYPE_HEARING_AID
                    ) {
                        return true
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                        device.type == AudioDeviceInfo.TYPE_BLE_HEADSET
                    ) {
                        return true
                    }
                }
            }
        }
        return false
    }

    /**
     * Plays the rest completion cue according to [alertModeName] and [vibrate].
     */
    fun playCue(context: Context, alertModeName: String, vibrate: Boolean) {
        if (alertModeName == "silent") return
        val appContext = context.applicationContext
        val shouldPlayAudio = when (alertModeName) {
            "vibrateOnly" -> false
            "mediaAuto" -> true
            // "headphoneOnly" and any unknown mode never play over speaker.
            else -> isHeadsetConnected(appContext)
        }
        if (shouldPlayAudio) {
            playSynthesizedChime(appContext)
        }
        if (vibrate) {
            triggerVibration(appContext)
        }
    }

    private fun playSynthesizedChime(appContext: Context) {
        val audioManager =
            appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val audioFormat = AudioFormat.Builder()
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setSampleRate(SAMPLE_RATE)
            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .build()

        val samples = chimeSamples
        val bufferSizeBytes = samples.size * 2

        synchronized(playbackLock) {
            releaseActivePlaybackLocked()

            val focusRequest = requestTransientDuckFocus(audioManager, audioAttributes)
            val track = try {
                AudioTrack.Builder()
                    .setAudioAttributes(audioAttributes)
                    .setAudioFormat(audioFormat)
                    .setBufferSizeInBytes(bufferSizeBytes)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
            } catch (_: Exception) {
                abandonFocus(audioManager, focusRequest)
                return
            }

            if (track.state != AudioTrack.STATE_INITIALIZED) {
                track.release()
                abandonFocus(audioManager, focusRequest)
                return
            }

            val written = track.write(samples, 0, samples.size)
            if (written <= 0) {
                track.release()
                abandonFocus(audioManager, focusRequest)
                return
            }

            activeTrack = track
            activeAudioManager = audioManager
            activeFocusRequest = focusRequest

            try {
                track.play()
            } catch (_: IllegalStateException) {
                releaseActivePlaybackLocked()
                return
            }

            val cleanup = Runnable {
                synchronized(playbackLock) {
                    releaseActivePlaybackLocked()
                }
            }
            activeCleanupRunnable = cleanup
            mainHandler.postDelayed(cleanup, TOTAL_DURATION_MS + FOCUS_RELEASE_DELAY_MS)
        }
    }

    private fun releaseActivePlaybackLocked() {
        activeCleanupRunnable?.let { mainHandler.removeCallbacks(it) }
        activeCleanupRunnable = null

        activeTrack?.let { track ->
            try {
                if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                    track.stop()
                }
            } catch (_: IllegalStateException) {
                // Ignore if track already stopped.
            }
            try {
                track.release()
            } catch (_: Exception) {
                // Ignore release errors on teardown.
            }
        }
        activeTrack = null

        activeAudioManager?.let { manager ->
            abandonFocus(manager, activeFocusRequest)
        }
        activeAudioManager = null
        activeFocusRequest = null
    }

    private fun requestTransientDuckFocus(
        audioManager: AudioManager,
        audioAttributes: AudioAttributes,
    ): AudioFocusRequest? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(audioAttributes)
                .setWillPauseWhenDucked(false)
                .setOnAudioFocusChangeListener { }
                .build()
            try {
                audioManager.requestAudioFocus(request)
            } catch (_: Exception) {
                // Best-effort ducking; still play chime if focus call fails.
            }
            request
        } else {
            @Suppress("DEPRECATION")
            try {
                audioManager.requestAudioFocus(
                    null,
                    AudioManager.STREAM_MUSIC,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK,
                )
            } catch (_: Exception) {
                // Best-effort ducking.
            }
            null
        }
    }

    private fun abandonFocus(audioManager: AudioManager, focusRequest: AudioFocusRequest?) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (focusRequest != null) {
                    audioManager.abandonAudioFocusRequest(focusRequest)
                }
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(null)
            }
        } catch (_: Exception) {
            // Ignore focus abandonment errors.
        }
    }

    private fun triggerVibration(appContext: Context) {
        val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager =
                appContext.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            appContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        if (vibrator == null || !vibrator.hasVibrator()) return

        val timings = longArrayOf(0L, 110L, 70L, 140L)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(timings, -1))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(timings, -1)
            }
        } catch (_: Exception) {
            // Do not crash on restricted or headless vibration hardware.
        }
    }

    private fun synthesizeDualToneChime(): ShortArray {
        val noteOneSamples = (SAMPLE_RATE * NOTE_ONE_DURATION_MS) / 1000
        val noteTwoSamples = (SAMPLE_RATE * NOTE_TWO_DURATION_MS) / 1000
        val output = ShortArray(noteOneSamples + noteTwoSamples)

        writeHannWindowedNote(
            output = output,
            offset = 0,
            sampleCount = noteOneSamples,
            frequencyHz = NOTE_ONE_HZ,
        )
        writeHannWindowedNote(
            output = output,
            offset = noteOneSamples,
            sampleCount = noteTwoSamples,
            frequencyHz = NOTE_TWO_HZ,
        )
        return output
    }

    private fun writeHannWindowedNote(
        output: ShortArray,
        offset: Int,
        sampleCount: Int,
        frequencyHz: Double,
    ) {
        if (sampleCount <= 1) return
        val maxSample = Short.MAX_VALUE * PEAK_AMPLITUDE
        val denom = (sampleCount - 1).toDouble()
        for (i in 0 until sampleCount) {
            val t = i.toDouble() / SAMPLE_RATE
            val hann = 0.5 * (1.0 - cos((2.0 * PI * i) / denom))
            val sample = sin(2.0 * PI * frequencyHz * t) * hann * maxSample
            output[offset + i] = sample.roundToInt()
                .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
                .toShort()
        }
    }
}
