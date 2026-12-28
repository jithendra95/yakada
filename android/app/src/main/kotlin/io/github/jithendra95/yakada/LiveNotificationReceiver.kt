package io.github.jithendra95.yakada

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Not exported, so only the system and our own notification can reach it. */
class LiveNotificationReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        when (intent.action) {
            LiveNotification.ACTION_BUTTON -> {
                val uri = intent.data ?: return
                if (LiveNotification.isDoubleTap()) return
                // Keeps the process alive until Dart has saved the change.
                val pending = goAsync()
                LiveNotificationActions.run(app, LiveNotification.actionOf(uri)) {
                    pending.finish()
                }
            }
            LiveNotification.ACTION_DISMISSED -> LiveNotification.onDismissed(app)
            LiveNotification.ACTION_REST_END, RestAlert.ACTION -> {
                // Keeps the process alive until the sound is over.
                val pending = goAsync()
                LiveNotification.refresh(app)
                RestAlert.whenQuiet(pending::finish)
            }
            // After a reboot or an update.
            else -> {
                RestAlert.restore(app)
                LiveNotification.refresh(app)
            }
        }
    }
}
