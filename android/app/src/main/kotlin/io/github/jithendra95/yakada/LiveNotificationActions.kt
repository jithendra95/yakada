package io.github.jithendra95.yakada

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint
import io.flutter.plugin.common.MethodChannel

/**
 * Sends each button tap to the one isolate that owns the workout.
 *
 * That is the app while it is open. Otherwise a short-lived engine runs
 * `workoutActionsMain`, which uses the same Dart controllers. Both never run at
 * the same time: the app waits in `attach` until that engine is gone.
 *
 * Everything here runs on the main thread, so no locks are needed.
 */
internal object LiveNotificationActions {
    private const val CHANNEL = "yakada/live_notification"

    /** The system stops a receiver after ten seconds. */
    private const val RECEIVER_LIMIT_MS = 9_000L
    private const val ENGINE_LIMIT_MS = 20_000L
    private const val ATTACH_LIMIT_MS = 8_000L

    private class Tap(val action: Map<String, Any?>, private var onDone: (() -> Unit)?) {
        fun finish() {
            onDone?.invoke()
            onDone = null
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private val waiting = ArrayDeque<Tap>()

    private var app: MethodChannel? = null
    private val sentToApp = mutableListOf<Tap>()

    private var engine: FlutterEngine? = null
    private var current: Tap? = null
    private var attaching: MethodChannel.Result? = null

    fun run(context: Context, action: Map<String, Any?>, onDone: () -> Unit) {
        val tap = Tap(action, onDone)
        handler.postDelayed(tap::finish, RECEIVER_LIMIT_MS)
        send(context, tap)
    }

    private fun send(context: Context, tap: Tap) {
        val app = app
        if (app == null) {
            waiting.add(tap)
            startEngine(context)
            return
        }
        sentToApp.add(tap)
        app.invokeMethod("action", tap.action, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (sentToApp.remove(tap)) tap.finish()
            }

            // The app could not start, so nobody uses the database.
            override fun error(code: String, message: String?, details: Any?) = retry()
            override fun notImplemented() = retry()

            private fun retry() {
                if (!sentToApp.remove(tap)) return
                waiting.add(tap)
                startEngine(context)
            }
        })
    }

    /** Creates the channel of the app. It gets taps after Dart calls `attach`. */
    fun connect(context: Context, engine: FlutterEngine): MethodChannel {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "attach" -> {
                    app = channel
                    if (this.engine == null) {
                        result.success(null)
                    } else {
                        attaching = result
                        handler.postDelayed({ releaseApp(result) }, ATTACH_LIMIT_MS)
                    }
                }
                else -> draw(context, call.method, call.arguments, result)
            }
        }
        return channel
    }

    private fun releaseApp(result: MethodChannel.Result?) {
        if (result == null || attaching !== result) return
        attaching = null
        result.success(null)
    }

    /** The activity is gone. Its unanswered taps run again without it. */
    fun detach(context: Context, channel: MethodChannel) {
        if (app !== channel) return
        app = null
        attaching = null
        val open = sentToApp.toList()
        sentToApp.clear()
        for (tap in open) {
            // A second ±15 s could count twice. The others change nothing then.
            if (tap.action["type"] == "adjust") tap.finish() else send(context, tap)
        }
    }

    private fun draw(
        context: Context,
        method: String,
        arguments: Any?,
        result: MethodChannel.Result,
    ) {
        when (method) {
            "show" -> LiveNotification.show(context, arguments as String)
            "cancel" -> LiveNotification.cancel(context)
            "scheduleAlert" -> RestAlert.schedule(context, arguments as String)
            "cancelAlert" -> RestAlert.cancel(context)
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun startEngine(context: Context) {
        if (engine != null) return
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        val started = FlutterEngine(context)
        engine = started
        val channel = MethodChannel(started.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "next" -> {
                    current?.finish()
                    current = waiting.removeFirstOrNull()
                    result.success(current?.action)
                }
                "done" -> {
                    result.success(null)
                    handler.post { stopEngine(context, started) }
                }
                else -> draw(context, call.method, call.arguments, result)
            }
        }
        started.dartExecutor.executeDartEntrypoint(
            DartEntrypoint(
                loader.findAppBundlePath(),
                "package:yakada/app/workout_actions.dart",
                "workoutActionsMain",
            ),
        )
        handler.postDelayed({ stopEngine(context, started) }, ENGINE_LIMIT_MS)
    }

    private fun stopEngine(context: Context, stopped: FlutterEngine) {
        if (engine !== stopped) return
        engine = null
        stopped.destroy()
        current?.finish()
        current = null
        releaseApp(attaching)
        // Taps that came after the last `next`.
        val late = waiting.toList()
        waiting.clear()
        late.forEach { send(context, it) }
    }
}
