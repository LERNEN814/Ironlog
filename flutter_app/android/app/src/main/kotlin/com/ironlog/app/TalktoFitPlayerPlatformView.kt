package com.ironlog.app

import android.content.Context
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.View
import app.talktofit.exerciseplayer.Exercise
import app.talktofit.exerciseplayer.ExerciseLibrary
import app.talktofit.exerciseplayer.ExercisePlayerView
import app.talktofit.exerciseplayer.ExerciseSex
import app.talktofit.exerciseplayer.ExerciseTheme
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.Executors

/**
 * Flutter [PlatformViewFactory] exposing TalktoFit's OpenGL ES 3
 * [ExercisePlayerView] under viewType `ironlog/talktofit_player`.
 */
class TalktoFitPlayerViewFactory(
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val params = args as? Map<String, Any?> ?: emptyMap()
        return TalktoFitPlayerPlatformView(context, messenger, viewId, params)
    }

    companion object {
        const val VIEW_TYPE = "ironlog/talktofit_player"
    }
}

private class TalktoFitPlayerPlatformView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
    initialParams: Map<String, Any?>,
) : PlatformView, MethodChannel.MethodCallHandler {

    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val playerView = ExercisePlayerView(context)
    private val channel = MethodChannel(messenger, "ironlog/talktofit_player_$viewId")

    private var currentClipId: String? = null
    private var currentExercise: Exercise? = null
    private var currentSex: ExerciseSex = ExerciseSex.MALE
    private var disposed = false

    init {
        channel.setMethodCallHandler(this)

        playerView.onReady = {
            if (!disposed) {
                channel.invokeMethod("onReady", null)
            }
        }
        playerView.onError = { err ->
            if (!disposed) {
                channel.invokeMethod("onError", err.message ?: "3D 动作加载失败")
            }
        }
        playerView.onMuscle = { index ->
            if (!disposed) {
                channel.invokeMethod("onMuscle", index)
            }
        }

        applyVisualParams(initialParams)
        val initialClipId = initialParams["clipId"] as? String
        if (!initialClipId.isNullOrBlank()) {
            loadClip(initialClipId, currentSex)
        }
        playerView.onResume()
    }

    override fun getView(): View = playerView

    override fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        playerView.onReady = null
        playerView.onError = null
        playerView.onMuscle = null
        try {
            playerView.onPause()
        } catch (_: Exception) {
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.success(false)
            return
        }
        when (call.method) {
            "load" -> {
                @Suppress("UNCHECKED_CAST")
                val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                applyVisualParams(args)
                val clipId = args["clipId"] as? String
                if (clipId.isNullOrBlank()) {
                    result.success(false)
                } else {
                    loadClip(clipId, currentSex)
                    result.success(true)
                }
            }
            "setPlaying" -> {
                val playing = call.arguments as? Boolean ?: true
                playerView.playing = playing
                result.success(true)
            }
            "setSpeed" -> {
                val speed = (call.arguments as? Number)?.toFloat() ?: 1f
                playerView.speed = speed.coerceIn(0.25f, 2.0f)
                result.success(true)
            }
            "setSex" -> {
                val sexName = call.arguments as? String
                val nextSex = parseSex(sexName)
                if (nextSex != currentSex) {
                    currentSex = nextSex
                    val clipId = currentClipId
                    if (!clipId.isNullOrBlank()) {
                        loadClip(clipId, nextSex)
                    }
                }
                result.success(true)
            }
            "setTheme" -> {
                @Suppress("UNCHECKED_CAST")
                val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                applyVisualParams(args)
                result.success(true)
            }
            "selectMuscle" -> {
                val index = (call.arguments as? Number)?.toInt() ?: 0
                playerView.muscle = index.coerceAtLeast(0)
                result.success(true)
            }
            "compareMistake" -> {
                @Suppress("UNCHECKED_CAST")
                val args = call.arguments as? Map<String, Any?>
                val mistakeId = args?.get("id") as? String
                if (mistakeId.isNullOrBlank()) {
                    playerView.compare(null)
                } else {
                    val wrong = args["wrong"] as? Boolean ?: true
                    val exercise = currentExercise
                    val matched = exercise?.mistakes?.firstOrNull { it.id == mistakeId }
                        ?: Exercise.Mistake(
                            id = mistakeId,
                            region = args["region"] as? String ?: "",
                            label = args["label"] as? String ?: mistakeId,
                        )
                    playerView.compare(matched, wrong)
                }
                result.success(true)
            }
            "onPause" -> {
                try {
                    playerView.onPause()
                } catch (_: Exception) {
                }
                result.success(true)
            }
            "onResume" -> {
                try {
                    playerView.onResume()
                } catch (_: Exception) {
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun applyVisualParams(params: Map<String, Any?>) {
        val isDark = params["isDark"] as? Boolean ?: true
        playerView.theme = if (isDark) ExerciseTheme.DARK else ExerciseTheme.LIGHT

        val accentInt = (params["accentColor"] as? Number)?.toInt()
        if (accentInt != null) {
            playerView.accent = accentInt
        } else {
            playerView.accent = Color.rgb(0xF0, 0x5A, 0x22)
        }

        val speed = (params["speed"] as? Number)?.toFloat()
        if (speed != null) {
            playerView.speed = speed.coerceIn(0.25f, 2.0f)
        }

        val playing = params["playing"] as? Boolean
        if (playing != null) {
            playerView.playing = playing
        }

        val sexArg = params["sex"] as? String
        if (sexArg != null) {
            currentSex = parseSex(sexArg)
        }
    }

    private fun parseSex(raw: String?): ExerciseSex =
        if (raw.equals("female", ignoreCase = true)) ExerciseSex.FEMALE else ExerciseSex.MALE

    private fun loadClip(clipId: String, sex: ExerciseSex) {
        currentClipId = clipId
        CATALOG_EXECUTOR.execute {
            try {
                val (library, map) = getOrLoadCatalog(appContext)
                val exercise = map[clipId]
                mainHandler.post {
                    if (disposed || currentClipId != clipId) return@post
                    if (exercise == null) {
                        channel.invokeMethod("onError", "未找到 3D 动作：$clipId")
                        return@post
                    }
                    currentExercise = exercise
                    playerView.compare(null)
                    playerView.load(exercise, sex, library)
                }
            } catch (e: Exception) {
                mainHandler.post {
                    if (!disposed) {
                        channel.invokeMethod("onError", e.message ?: "3D 动作资源加载失败")
                    }
                }
            }
        }
    }

    companion object {
        const val VIEW_TYPE = "ironlog/talktofit_player"
        private const val ASSETS_FOLDER = "talktofit"

        private val CATALOG_LOCK = Any()
        private val CATALOG_EXECUTOR = Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "TalktoFitCatalogLoader").apply { isDaemon = true }
        }

        @Volatile
        private var cachedLibrary: ExerciseLibrary? = null

        @Volatile
        private var cachedById: Map<String, Exercise>? = null

        private fun getOrLoadCatalog(appContext: Context): Pair<ExerciseLibrary, Map<String, Exercise>> {
            val lib = cachedLibrary
            val byId = cachedById
            if (lib != null && byId != null) {
                return lib to byId
            }
            synchronized(CATALOG_LOCK) {
                val existingLib = cachedLibrary
                val existingById = cachedById
                if (existingLib != null && existingById != null) {
                    return existingLib to existingById
                }
                val newLib = ExerciseLibrary(appContext.assets, ASSETS_FOLDER)
                val exercises = newLib.exercises()
                val newMap = exercises.associateBy { it.id }
                cachedLibrary = newLib
                cachedById = newMap
                return newLib to newMap
            }
        }
    }
}
