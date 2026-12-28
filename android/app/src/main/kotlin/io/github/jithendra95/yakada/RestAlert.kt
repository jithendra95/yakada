package io.github.jithendra95.yakada

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log
import org.json.JSONObject

/**
 * Rings when a rest ends, with the app open, in the background, or closed.
 *
 * The app plays the sound itself, as an alarm. A notification sound follows the
 * ringer, so a phone on silent or vibrate would make no sound. Some vendors also
 * mute notification channels by default.
 */
internal object RestAlert {
    const val ACTION = "rest_alert"

    /** Used only while no workout notification exists. */
    private const val ID = 1

    /** An alert found later than this, for example after a reboot, stays quiet. */
    private const val MAX_LATENESS_MS = 60_000L

    /** One play is about a second long and easy to miss in a gym. */
    private const val PLAYS = 2
    private val VIBRATION = longArrayOf(0, 400, 200, 400, 200, 400)

    private var player: MediaPlayer? = null
    private val waiting = mutableListOf<() -> Unit>()

    private fun prefs(context: Context) =
        context.getSharedPreferences("rest_alert", Context.MODE_PRIVATE)

    fun schedule(context: Context, json: String) {
        stop(context)
        prefs(context).edit().putString("alert", json).apply()
        setAlarm(context, JSONObject(json).getLong("endsAt"), alarm(context))
    }

    fun cancel(context: Context) {
        stop(context)
        prefs(context).edit().clear().apply()
        alarms(context).cancel(alarm(context))
        notifications(context).cancel(ID)
    }

    /** Alarms do not survive a reboot or an update. */
    fun restore(context: Context) {
        val json = prefs(context).getString("alert", null) ?: return
        val endsAt = JSONObject(json).getLong("endsAt")
        if (endsAt > System.currentTimeMillis()) setAlarm(context, endsAt, alarm(context))
    }

    /** Rings once per rest, no matter how many callers notice its end. */
    fun ringIfDue(context: Context) {
        val json = prefs(context).getString("alert", null) ?: return
        val alert = JSONObject(json)
        val late = System.currentTimeMillis() - alert.getLong("endsAt")
        if (late < 0) return
        prefs(context).edit().clear().apply()
        alarms(context).cancel(alarm(context))
        if (late > MAX_LATENESS_MS) return
        if (!LiveNotification.isActive(context)) postSimple(context, alert.getString("text"))
        if (alert.getBoolean("vibrate")) vibrate(context)
        if (!alert.isNull("sound")) play(context, alert.getString("sound"))
    }

    /** Calls [done] when the sound is over, so the system keeps the process. */
    fun whenQuiet(done: () -> Unit) {
        if (player == null) done() else waiting.add(done)
    }

    @Suppress("DEPRECATION")
    private fun play(context: Context, name: String) {
        stop(context)
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        try {
            // Code shrinking hides the constant, so look the file up by name.
            val id = context.resources.getIdentifier(name, "raw", context.packageName)
            val attributes = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val started =
                MediaPlayer.create(context, id, attributes, audio.generateAudioSessionId())
                    ?: throw IllegalStateException("No player for $name")
            player = started
            var left = PLAYS
            started.setOnCompletionListener {
                if (--left > 0) it.start() else stop(context)
            }
            started.setOnErrorListener { _, _, _ ->
                stop(context)
                true
            }
            // Lowers the music. The alert still plays if the system refuses.
            audio.requestAudioFocus(
                null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK,
            )
            started.start()
        } catch (error: Exception) {
            Log.w("RestAlert", "Cannot play $name", error)
            stop(context)
        }
    }

    @Suppress("DEPRECATION")
    private fun stop(context: Context) {
        player?.let {
            player = null
            it.release()
            (context.getSystemService(Context.AUDIO_SERVICE) as AudioManager)
                .abandonAudioFocus(null)
        }
        val done = waiting.toList()
        waiting.clear()
        done.forEach { it() }
    }

    @Suppress("DEPRECATION")
    private fun vibrate(context: Context) {
        val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        // The alarm usage works in the background and with the ringer off.
        when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU -> vibrator.vibrate(
                VibrationEffect.createWaveform(VIBRATION, -1),
                VibrationAttributes.createForUsage(VibrationAttributes.USAGE_ALARM),
            )
            else -> vibrator.vibrate(
                VIBRATION, -1,
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build(),
            )
        }
    }

    private fun postSimple(context: Context, text: String) {
        val notification = LiveNotification.alertBuilder(context)
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(LiveNotification.ACCENT)
            .setContentTitle("Rest is over")
            .setContentText(text)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(LiveNotification.openApp(context))
            .build()
        notifications(context).notify(ID, notification)
    }

    private fun alarm(context: Context) = LiveNotification.broadcast(context, ACTION)

    fun setAlarm(context: Context, at: Long, intent: PendingIntent) {
        val alarms = alarms(context)
        val isExact =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        when {
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M ->
                alarms.setExact(AlarmManager.RTC_WAKEUP, at, intent)
            isExact -> alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
            else -> alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent)
        }
    }

    private fun alarms(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun notifications(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}
