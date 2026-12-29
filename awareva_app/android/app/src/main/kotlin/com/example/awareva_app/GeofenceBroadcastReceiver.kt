package com.example.awareva_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofenceStatusCodes
import com.google.android.gms.location.GeofencingEvent

/**
 * Receives Android GeofencingClient transition intents (enter/exit) and forwards
 * them to any active Dart listener via [GeofenceEventDispatcher].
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
            GeofenceEventDispatcher.dispatch(
                reminderId = geofence.requestId,
                transition = transition,
            )
        }
    }

    companion object {
        private const val TAG = "GeofenceReceiver"
    }
}

object GeofenceEventDispatcher {
    @Volatile
    var listener: ((Map<String, Any>) -> Unit)? = null

    fun dispatch(reminderId: String, transition: String) {
        listener?.invoke(
            mapOf(
                "reminderId" to reminderId,
                "transition" to transition,
                "timestamp" to System.currentTimeMillis(),
            ),
        )
    }
}
