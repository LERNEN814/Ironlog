package com.ironlog.app

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Synthesizes and plays a cached 48kHz stereo harmonic WAV rest-completion chime
 * via Android `MediaPlayer` over `USAGE_MEDIA` with transient ducking focus.
 *
 * Leading and trailing silence ensures Bluetooth A2DP sinks wake and flush the
 * entire chime before audio focus is released.
 */
object RestCuePlayer {
    private const val SAMPLE_RATE = 48_000
    private const val CHANNELS = 2
    private const val BYTES_PER_FRAME = CHANNELS * 2
    private const val LEAD_SILENCE_MS = 120
    private const val NOTE_ONE_DURATION_MS = 380
    private const val GAP_MS = 40
    private const val NOTE_TWO_DURATION_MS = 530
    private const val TAIL_SILENCE_MS = 350
    private const val TOTAL_DURATION_MS =
        LEAD_SILENCE_MS + NOTE_ONE_DURATION_MS + GAP_MS + NOTE_TWO_DURATION_MS + TAIL_SILENCE_MS
    private const val SAFETY_CLEANUP_TIMEOUT_MS = 4000L

    private const val NOTE_ONE_HZ = 1046.5 // C6
    private const val NOTE_TWO_HZ = 1568.0 // G6
    private const val CHIME_FILE_NAME = "ironlog_rest_chime_v2.wav"

    private val mainHandler = Handler(Looper.getMainLooper())
    private val playbackLock = Any()
    private val wavLock = Any()

    private var activePlayer: MediaPlayer? = null
    private var activeAudioManager: AudioManager? = null
    private var activeFocusRequest: AudioFocusRequest? = null
    private var activeCleanupRunnable: Runnable? = null
    private var activeWakeLock: PowerManager.WakeLock? = null
    private var activeOnComplete: (() -> Unit)? = null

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
                AudioDeviceInfo.TYPE_BLUETOOTH_SCO,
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
     * Plays the rest completion cue according to [alertModeName] and [vibrate],
     * holding a bounded partial wake lock until playback/vibration finishes and
     * invoking [onComplete] once settled.
     */
    fun playCue(
        context: Context,
        alertModeName: String,
        vibrate: Boolean,
        onComplete: (() -> Unit)? = null,
    ) {
        if (alertModeName == "silent") {
            if (onComplete != null) {
                mainHandler.post { onComplete() }
            }
            return
        }
        val appContext = context.applicationContext
        val shouldPlayAudio = when (alertModeName) {
            "vibrateOnly" -> false
            "mediaAuto" -> true
            // "headphoneOnly" and any unknown mode never play over speaker.
            else -> isHeadsetConnected(appContext)
        }
        if (shouldPlayAudio) {
            playSynthesizedChime(appContext, onComplete)
        }
        if (vibrate) {
            triggerVibration(appContext)
        }
        if (!shouldPlayAudio && onComplete != null) {
            if (vibrate) {
                mainHandler.postDelayed({ onComplete() }, 450L)
            } else {
                mainHandler.post { onComplete() }
            }
        }
    }

    private fun playSynthesizedChime(
        appContext: Context,
        onComplete: (() -> Unit)? = null,
    ) {
        val audioManager =
            appContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: run {
                onComplete?.let { mainHandler.post { it() } }
                return
            }
        val wavFile = ensureChimeWavFile(appContext) ?: run {
            onComplete?.let { mainHandler.post { it() } }
            return
        }

        val audioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        synchronized(playbackLock) {
            releaseActivePlaybackLocked()

            activeWakeLock = acquirePlaybackWakeLock(appContext)
            val focusRequest = requestTransientDuckFocus(audioManager, audioAttributes)
            val player = MediaPlayer()
            try {
                player.setAudioAttributes(audioAttributes)
                player.setDataSource(wavFile.absolutePath)
                player.setVolume(1.0f, 1.0f)
                player.prepare()
            } catch (_: Exception) {
                try {
                    player.release()
                } catch (_: Exception) {
                }
                abandonFocus(audioManager, focusRequest)
                releaseWakeLockLocked()
                if (onComplete != null) {
                    mainHandler.post { onComplete() }
                }
                return
            }

            activePlayer = player
            activeAudioManager = audioManager
            activeFocusRequest = focusRequest
            activeOnComplete = onComplete

            player.setOnCompletionListener { finished ->
                synchronized(playbackLock) {
                    if (activePlayer === finished) {
                        releaseActivePlaybackLocked()
                    } else {
                        try {
                            finished.release()
                        } catch (_: Exception) {
                        }
                    }
                }
            }

            player.setOnErrorListener { errored, _, _ ->
                synchronized(playbackLock) {
                    if (activePlayer === errored) {
                        releaseActivePlaybackLocked()
                    } else {
                        try {
                            errored.release()
                        } catch (_: Exception) {
                        }
                    }
                }
                true
            }

            try {
                player.start()
            } catch (_: Exception) {
                releaseActivePlaybackLocked()
                return
            }

            val safetyCleanup = Runnable {
                synchronized(playbackLock) {
                    if (activePlayer === player) {
                        releaseActivePlaybackLocked()
                    }
                }
            }
            activeCleanupRunnable = safetyCleanup
            mainHandler.postDelayed(safetyCleanup, SAFETY_CLEANUP_TIMEOUT_MS)
        }
    }

    private fun releaseActivePlaybackLocked() {
        activeCleanupRunnable?.let { mainHandler.removeCallbacks(it) }
        activeCleanupRunnable = null

        val onComplete = activeOnComplete
        activeOnComplete = null

        activePlayer?.let { player ->
            try {
                if (player.isPlaying) {
                    player.stop()
                }
            } catch (_: IllegalStateException) {
                // Ignore if player already stopped.
            }
            try {
                player.reset()
            } catch (_: Exception) {
            }
            try {
                player.release()
            } catch (_: Exception) {
                // Ignore release errors on teardown.
            }
        }
        activePlayer = null

        activeAudioManager?.let { manager ->
            abandonFocus(manager, activeFocusRequest)
        }
        activeAudioManager = null
        activeFocusRequest = null
        releaseWakeLockLocked()

        if (onComplete != null) {
            mainHandler.post { onComplete() }
        }
    }

    private fun acquirePlaybackWakeLock(appContext: Context): PowerManager.WakeLock? {
        return try {
            val powerManager =
                appContext.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return null
            powerManager.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "IronLog:RestCuePlayback")
                .apply {
                    setReferenceCounted(false)
                    acquire(5_000L)
                }
        } catch (_: Exception) {
            null
        }
    }

    private fun releaseWakeLockLocked() {
        val lock = activeWakeLock
        activeWakeLock = null
        if (lock != null) {
            try {
                if (lock.isHeld) {
                    lock.release()
                }
            } catch (_: Exception) {
            }
        }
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
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val effect = VibrationEffect.createWaveform(timings, -1)
                val attributes = VibrationAttributes.Builder()
                    .setUsage(VibrationAttributes.USAGE_ALARM)
                    .build()
                vibrator.vibrate(effect, attributes)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(timings, -1))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(timings, -1)
            }
        } catch (_: Exception) {
            // Do not crash on restricted or headless vibration hardware.
        }
    }

    private fun ensureChimeWavFile(appContext: Context): File? {
        val totalFrames = (SAMPLE_RATE * TOTAL_DURATION_MS) / 1000
        val expectedLength = 44L + totalFrames * BYTES_PER_FRAME
        val target = File(appContext.cacheDir, CHIME_FILE_NAME)
        synchronized(wavLock) {
            if (target.exists() && target.length() == expectedLength) {
                return target
            }
            return try {
                val wavBytes = synthesizeStereoHarmonicWav(totalFrames)
                FileOutputStream(target).use { out ->
                    out.write(wavBytes)
                    out.flush()
                }
                target
            } catch (_: Exception) {
                null
            }
        }
    }

    private fun synthesizeStereoHarmonicWav(totalFrames: Int): ByteArray {
        val leadFrames = (SAMPLE_RATE * LEAD_SILENCE_MS) / 1000
        val noteOneFrames = (SAMPLE_RATE * NOTE_ONE_DURATION_MS) / 1000
        val gapFrames = (SAMPLE_RATE * GAP_MS) / 1000
        val noteTwoFrames = (SAMPLE_RATE * NOTE_TWO_DURATION_MS) / 1000

        val mono = DoubleArray(totalFrames)
        writeHarmonicBell(
            output = mono,
            startFrame = leadFrames,
            frameCount = noteOneFrames,
            frequencyHz = NOTE_ONE_HZ,
            peakAmplitude = 0.90,
            decayRate = 6.5,
        )
        writeHarmonicBell(
            output = mono,
            startFrame = leadFrames + noteOneFrames + gapFrames,
            frameCount = noteTwoFrames,
            frequencyHz = NOTE_TWO_HZ,
            peakAmplitude = 0.92,
            decayRate = 5.0,
        )

        val pcmDataSize = totalFrames * BYTES_PER_FRAME
        val buffer = ByteBuffer.allocate(44 + pcmDataSize).order(ByteOrder.LITTLE_ENDIAN)

        // RIFF/WAVE header
        buffer.put('R'.code.toByte())
        buffer.put('I'.code.toByte())
        buffer.put('F'.code.toByte())
        buffer.put('F'.code.toByte())
        buffer.putInt(36 + pcmDataSize)
        buffer.put('W'.code.toByte())
        buffer.put('A'.code.toByte())
        buffer.put('V'.code.toByte())
        buffer.put('E'.code.toByte())

        // fmt chunk
        buffer.put('f'.code.toByte())
        buffer.put('m'.code.toByte())
        buffer.put('t'.code.toByte())
        buffer.put(' '.code.toByte())
        buffer.putInt(16)
        buffer.putShort(1) // PCM
        buffer.putShort(CHANNELS.toShort())
        buffer.putInt(SAMPLE_RATE)
        buffer.putInt(SAMPLE_RATE * BYTES_PER_FRAME)
        buffer.putShort(BYTES_PER_FRAME.toShort())
        buffer.putShort(16) // Bits per sample

        // data chunk
        buffer.put('d'.code.toByte())
        buffer.put('a'.code.toByte())
        buffer.put('t'.code.toByte())
        buffer.put('a'.code.toByte())
        buffer.putInt(pcmDataSize)

        for (i in 0 until totalFrames) {
            val sample = (mono[i].coerceIn(-1.0, 1.0) * Short.MAX_VALUE)
                .roundToInt()
                .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
                .toShort()
            buffer.putShort(sample)
            buffer.putShort(sample)
        }
        return buffer.array()
    }

    private fun writeHarmonicBell(
        output: DoubleArray,
        startFrame: Int,
        frameCount: Int,
        frequencyHz: Double,
        peakAmplitude: Double,
        decayRate: Double,
    ) {
        if (frameCount <= 1) return
        val attackSeconds = 0.006
        val tailFadeFrames = min(frameCount, (SAMPLE_RATE * 0.025).toInt())
        val twoPiF = 2.0 * PI * frequencyHz
        for (i in 0 until frameCount) {
            val idx = startFrame + i
            if (idx >= output.size) break
            val t = i.toDouble() / SAMPLE_RATE
            val a = min(1.0, t / attackSeconds)
            val attack = a * a * (3.0 - 2.0 * a)
            val decay = exp(-t * decayRate)
            val endFade = if (i >= frameCount - tailFadeFrames) {
                (frameCount - 1 - i).toDouble() / tailFadeFrames
            } else {
                1.0
            }
            val wave = (
                sin(twoPiF * t) +
                    0.45 * sin(2.0 * twoPiF * t) +
                    0.18 * sin(3.0 * twoPiF * t)
                ) / 1.63
            output[idx] += wave * peakAmplitude * attack * decay * endFade
        }
    }
}
