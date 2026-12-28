package io.github.jithendra95.yakada

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.SystemClock
import android.text.format.DateFormat
import android.view.View
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import org.json.JSONObject
import java.util.Date

/**
 * The one notification of the active workout. It shows the next set, counts the
 * rest down, and then says that the rest is over.
 *
 * Dart sends finished texts. They stay in the preferences, so an alarm can end
 * the rest after the process dies. The system draws all running times, so nothing
 * wakes up every second and no foreground service is needed.
 */
internal object LiveNotification {
    const val ACTION_OPEN = "io.github.jithendra95.yakada.OPEN_WORKOUT"
    const val ACTION_REST_END = "rest_end"
    const val ACTION_DISMISSED = "dismissed"
    const val ACTION_BUTTON = "button"
    const val ACCENT = 0xFFE4000B.toInt()

    private const val ID = 2

    /**
     * Has normal importance and no sound. Phones list silent channels last and
     * can hide them on the lock screen.
     */
    private const val CHANNEL = "active_workout"

    /** Pops up on the screen. [RestAlert] makes the sound. */
    private const val ALERT_CHANNEL = "alert"

    /** The countdown shows 0:00 for one second before it turns negative. */
    private const val TIMEOUT_SLACK_MS = 900L

    /**
     * Older Android versions keep the timeout of a replaced notification. A new
     * long one overwrites it.
     */
    private const val LONG_TIMEOUT_MS = 48 * 60 * 60 * 1000L

    /** A second tap this soon after the buttons changed was meant for the old one. */
    private const val DOUBLE_TAP_MS = 700L

    /** The logger shows its own banner, so nothing needs to pop up over it. */
    var isAppVisible = false

    private var buttonsChangedAt = 0L

    private fun prefs(context: Context) =
        context.getSharedPreferences("live_notification", Context.MODE_PRIVATE)

    /** Null also for content of version 0.2.0, which had other fields. */
    private fun load(context: Context): JSONObject? =
        prefs(context).getString("content", null)
            ?.let { runCatching { JSONObject(it) }.getOrNull() }
            ?.takeIf { it.has("title") }

    private fun save(context: Context, content: JSONObject, isDismissed: Boolean) =
        prefs(context).edit()
            .putString("content", content.toString())
            .putBoolean("dismissed", isDismissed)
            .apply()

    fun isActive(context: Context) = load(context) != null

    /** A swiped notification stays away until the next rest starts or ends. */
    fun show(context: Context, json: String) {
        // Dart can notice the end of a rest before the alarm does.
        val oldRest = load(context)?.optJSONObject("rest")
        if (oldRest != null && isOver(oldRest)) refresh(context)

        val content = JSONObject(json)
        val rest = content.optJSONObject("rest")
        val isNewRest = rest != null && rest.getString("key") != oldRest?.getString("key")
        // "Rest is over" stays until you do something with the next set.
        val old = load(context)
        if (rest == null && old != null && old.has("overAt") &&
            old.opt("nextSetId") == content.opt("nextSetId")
        ) {
            content.put("overAt", old.getLong("overAt"))
            content.put("isPopup", old.getBoolean("isPopup"))
            // Another post right after the pop-up could hide it.
            if (content.toString() == old.toString()) return
        }
        save(context, content, prefs(context).getBoolean("dismissed", false) && !isNewRest)
        refresh(context)
    }

    fun cancel(context: Context) {
        prefs(context).edit().clear().apply()
        alarms(context).cancel(restEnd(context))
        notifications(context).cancel(ID)
    }

    private fun isOver(rest: JSONObject) = rest.getLong("endsAt") <= System.currentTimeMillis()

    /** Draws the stored content for the current time. Rings if a rest is over. */
    fun refresh(context: Context) {
        load(context)?.let { draw(context, it) }
        RestAlert.ringIfDue(context)
    }

    private fun draw(context: Context, content: JSONObject) {
        val rest = content.optJSONObject("rest")
        var isAlert = false
        if (rest == null) {
            alarms(context).cancel(restEnd(context))
        } else if (isOver(rest)) {
            isAlert = !isAppVisible
            content.remove("rest")
            content.put("overAt", rest.getLong("endsAt"))
            content.put("isPopup", isAlert)
            save(context, content, false)
            alarms(context).cancel(restEnd(context))
        } else {
            RestAlert.setAlarm(context, rest.getLong("endsAt"), restEnd(context))
        }
        if (prefs(context).getBoolean("dismissed", false)) return
        post(context, build(context, content, isAlert))
    }

    /** The user swiped the notification away, or the countdown timed out. */
    fun onDismissed(context: Context) {
        val content = load(context) ?: return
        val rest = content.optJSONObject("rest")
        if (rest != null && isOver(rest)) refresh(context) else save(context, content, true)
    }

    fun isDoubleTap(): Boolean =
        SystemClock.elapsedRealtime() - buttonsChangedAt < DOUBLE_TAP_MS

    private fun build(context: Context, content: JSONObject, isAlert: Boolean): Notification {
        val rest = content.optJSONObject("rest")
        val isRestOver = content.has("overAt")
        val setId = content.textOrNull("nextSetId")
        val startedAt = if (content.isNull("startedAt")) null else content.getLong("startedAt")
        val key = rest?.getString("key")
        // Every redraw keeps the channel. A change could make it pop up again.
        val channel =
            if (isRestOver && content.getBoolean("isPopup")) ALERT_CHANNEL else CHANNEL
        val builder = builder(
            context, channel, if (key != null) "rest $key" else "work $setId",
        )

        // The header shows the workout and its running time.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder.setSubText(content.getString("workout"))
        }
        if (startedAt == null) {
            builder.setShowWhen(false)
        } else {
            builder.setShowWhen(true).setWhen(startedAt).setUsesChronometer(true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Removes the countdown at zero even if the alarm comes late.
            builder.setTimeoutAfter(
                if (rest == null) LONG_TIMEOUT_MS
                else rest.getLong("endsAt") - System.currentTimeMillis() + TIMEOUT_SLACK_MS,
            )
        }
        builder.setOnlyAlertOnce(!isAlert)

        val title = content.getString("title")
        val text = content.getString("text")
        when {
            rest != null -> {
                val endsAt = rest.getLong("endsAt")
                val end = DateFormat.getTimeFormat(context).format(Date(endsAt))
                builder.setContentTitle(title).setContentText("Rest until $end. $text")
            }
            isRestOver ->
                builder.setContentTitle("Rest is over").setContentText("$title: $text")
            else -> builder.setContentTitle(title).setContentText(text)
        }
        // Android 6 and older have no countdown view and keep the plain texts.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder.setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(view(context, R.layout.notification_small, content))
                .setCustomBigContentView(view(context, R.layout.notification_big, content))
            if (isRestOver) {
                builder.setCustomHeadsUpContentView(
                    view(context, R.layout.notification_small, content),
                )
            }
        }

        if (key != null) {
            addButton(context, builder, "−15 s", "adjust", key, -15)
            addButton(context, builder, "+15 s", "adjust", key, 15)
            addButton(context, builder, "Skip", "skip", key)
        } else if (setId != null) {
            addButton(context, builder, "Complete set", "complete", setId)
        }
        return builder.build()
    }

    /** Fills either layout. The small one has no [R.id.last] and no [R.id.label]. */
    @RequiresApi(Build.VERSION_CODES.N)
    private fun view(context: Context, layout: Int, content: JSONObject): RemoteViews {
        val views = RemoteViews(context.packageName, layout)
        val endsAt = content.optJSONObject("rest")?.getLong("endsAt")
        val isRestOver = content.has("overAt")
        val isBig = layout == R.layout.notification_big
        val title = content.getString("title")
        val text = content.getString("text")
        // Long names would push the set out of the small view.
        val isShort = isRestOver && !isBig
        views.setTextViewText(R.id.title, if (isShort) "Rest is over" else title)
        views.setTextViewText(R.id.text, text)
        if (isBig) {
            val last = content.textOrNull("last")
            views.setTextViewText(R.id.last, last)
            views.setViewVisibility(R.id.last, if (last == null) View.GONE else View.VISIBLE)
            views.setTextViewText(R.id.label, if (isRestOver) "Rest is over" else "Rest")
            views.setViewVisibility(
                R.id.timer_row,
                if (endsAt != null || isRestOver) View.VISIBLE else View.GONE,
            )
        }

        // The system can reuse the views of the last post, so hide and stop the
        // countdown explicitly.
        val now = SystemClock.elapsedRealtime()
        val base = if (endsAt == null) now else endsAt - System.currentTimeMillis() + now
        views.setViewVisibility(R.id.time, if (endsAt == null) View.GONE else View.VISIBLE)
        views.setChronometerCountDown(R.id.time, true)
        views.setChronometer(R.id.time, base, null, endsAt != null)
        return views
    }

    private fun JSONObject.textOrNull(name: String) =
        if (isNull(name)) null else getString(name)

    @Suppress("DEPRECATION")
    private fun builder(
        context: Context,
        channel: String,
        buttons: String,
    ): Notification.Builder {
        // Stored, because a tap can start a new process that draws the same buttons.
        if (buttons != prefs(context).getString("buttons", null)) {
            prefs(context).edit().putString("buttons", buttons).apply()
            buttonsChangedAt = SystemClock.elapsedRealtime()
        }
        val builder =
            when {
                channel == ALERT_CHANNEL -> alertBuilder(context)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                    Notification.Builder(context, CHANNEL)
                else -> Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
            }
        builder
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(ACCENT)
            .setOngoing(true)
            .setLocalOnly(true)
            .setCategory("workout")
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(openApp(context))
            .setDeleteIntent(broadcast(context, ACTION_DISMISSED))
        return builder
    }

    fun openApp(context: Context): PendingIntent {
        val open = Intent(context, MainActivity::class.java)
            .setAction(ACTION_OPEN)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        return PendingIntent.getActivity(context, 0, open, FLAGS)
    }

    @Suppress("DEPRECATION")
    fun alertBuilder(context: Context): Notification.Builder {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            // Old versions pop up only what vibrates or makes a sound.
            return Notification.Builder(context)
                .setPriority(Notification.PRIORITY_HIGH)
                .setVibrate(longArrayOf(0))
        }
        val manager = notifications(context)
        // Version 0.2.0 had one channel per sound.
        manager.notificationChannels.filter { it.id.startsWith("rest_") }
            .forEach { manager.deleteNotificationChannel(it.id) }
        val channel = NotificationChannel(
            ALERT_CHANNEL, "Rest is over", NotificationManager.IMPORTANCE_HIGH,
        )
        channel.description = "Pops up when a rest ends. Set the sound in the app."
        channel.setSound(null, null)
        channel.enableVibration(false)
        channel.setShowBadge(false)
        channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        manager.createNotificationChannel(channel)
        return Notification.Builder(context, ALERT_CHANNEL)
    }

    /**
     * The URI makes the intent of each target unique. Otherwise a new
     * notification would redirect a tap that is already on its way.
     */
    @Suppress("DEPRECATION")
    private fun addButton(
        context: Context,
        builder: Notification.Builder,
        label: String,
        type: String,
        id: String,
        seconds: Int = 0,
    ) {
        val uri = Uri.Builder().scheme("workout").authority(type)
            .appendPath(id).appendPath("$seconds").build()
        val intent = broadcast(context, ACTION_BUTTON, uri)
        builder.addAction(
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val icon = Icon.createWithResource(context, R.drawable.ic_notification)
                Notification.Action.Builder(icon, label, intent).build()
            } else {
                Notification.Action.Builder(R.drawable.ic_notification, label, intent).build()
            },
        )
    }

    /** The map that `WorkoutAction.fromMap` reads. */
    fun actionOf(uri: Uri): Map<String, Any?> = mapOf(
        "type" to uri.authority,
        "id" to uri.pathSegments[0],
        "seconds" to uri.pathSegments[1].toInt(),
    )

    private fun post(context: Context, notification: Notification) {
        val manager = notifications(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL, "Active workout", NotificationManager.IMPORTANCE_DEFAULT,
            )
            channel.description = "Shows the rest timer and the next set. Makes no sound."
            channel.setSound(null, null)
            channel.enableVibration(false)
            channel.setShowBadge(false)
            channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            // Version 0.2.0 used a silent channel. Its importance cannot change.
            manager.deleteNotificationChannel("workout")
            manager.createNotificationChannel(channel)
        }
        // Without permission the system drops it, and nothing else depends on it.
        manager.notify(ID, notification)
    }

    private fun restEnd(context: Context) = broadcast(context, ACTION_REST_END)

    fun broadcast(context: Context, action: String, data: Uri? = null): PendingIntent {
        val intent = Intent(context, LiveNotificationReceiver::class.java)
            .setAction(action)
            .setData(data)
            .addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
        return PendingIntent.getBroadcast(context, 0, intent, FLAGS)
    }

    private val FLAGS = PendingIntent.FLAG_UPDATE_CURRENT or
        (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)

    private fun alarms(context: Context) =
        context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    private fun notifications(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}
