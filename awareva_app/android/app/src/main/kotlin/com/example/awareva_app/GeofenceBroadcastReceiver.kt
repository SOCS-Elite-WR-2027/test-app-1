package com.example.awareva_app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofenceStatusCodes
import com.google.android.gms.location.GeofencingEvent

/**
 * Receives Android GeofencingClient transition intents (enter/exit), forwards
 * them to any active Dart listener via [GeofenceEventDispatcher], and posts a
 * local notification when the app is in the background or closed.
 */
class GeofenceBroadcastReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError()) {
            val message = GeofenceStatusCodes.getStatusCodeString(event.errorCode)
            Log.e(TAG, "Geofencing error: $message")
            return
        }

        val transition = when (event.geofenceTransition) {
            Geofence.GEOFENCE_TRANSITION_ENTER -> "arrive"
            Geofence.GEOFENCE_TRANSITION_EXIT -> "depart"
            else -> return
        }

        val triggering = event.triggeringGeofences ?: return
        for (geofence in triggering) {
            val reminderId = geofence.requestId
            val hadActiveListener = GeofenceEventDispatcher.dispatch(
                reminderId = reminderId,
                transition = transition,
            )
            // When the app is closed or backgrounded without an active Dart
            // stream listener, post the notification directly from native code.
            if (!hadActiveListener) {
                postNativeGeofenceNotification(context, reminderId, transition)
            }
        }
    }

    private fun postNativeGeofenceNotification(
        context: Context,
        reminderId: String,
        transition: String,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                return
            }
        }

        ensureLocationChannel(context)

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_REMINDER_ID, reminderId)
        }
        val pendingIntent = PendingIntent.getActivity(
            context,
            reminderId.hashCode(),
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val title = if (transition == "depart") {
            "Location reminder (Departure)"
        } else {
            "Location reminder (Arrival)"
        }

        val notification = NotificationCompat.Builder(context, LOCATION_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText("Tap to open your reminder.")
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        NotificationManagerCompat.from(context).notify(
            reminderId.hashCode(),
            notification,
        )
    }

    private fun ensureLocationChannel(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return
        if (manager.getNotificationChannel(LOCATION_CHANNEL_ID) != null) {
            return
        }
        val channel = NotificationChannel(
            LOCATION_CHANNEL_ID,
            "Location Reminders",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Alerts when you arrive at or depart from a saved place."
        }
        manager.createNotificationChannel(channel)
    }

    companion object {
        private const val TAG = "GeofenceReceiver"
        const val LOCATION_CHANNEL_ID = "awareva_location_reminders"
        const val EXTRA_REMINDER_ID = "awareva_reminder_id"
    }
}

object GeofenceEventDispatcher {
    @Volatile
    var listener: ((Map<String, Any>) -> Unit)? = null

    fun dispatch(reminderId: String, transition: String): Boolean {
        val current = listener ?: return false
        current.invoke(
            mapOf(
                "reminderId" to reminderId,
                "transition" to transition,
                "timestamp" to System.currentTimeMillis(),
            ),
        )
        return true
    }
}
