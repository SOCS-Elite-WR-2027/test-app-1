package com.example.awareva_app

import android.Manifest
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.content.ContextCompat
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingClient
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private lateinit var geofencingClient: GeofencingClient

    private val geofencePendingIntent: PendingIntent by lazy {
        val intent = Intent(this, GeofenceBroadcastReceiver::class.java)
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        PendingIntent.getBroadcast(this, 0, intent, flags)
    }

    private var initialLaunchReminderId: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        geofencingClient = LocationServices.getGeofencingClient(this)
        initialLaunchReminderId =
            intent?.getStringExtra(GeofenceBroadcastReceiver.EXTRA_REMINDER_ID)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL,
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                GeofenceEventDispatcher.listener = { payload ->
                    runOnUiThread { events?.success(payload) }
                }
            }

            override fun onCancel(arguments: Any?) {
                GeofenceEventDispatcher.listener = null
            }
        })
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "registerGeofence" -> registerGeofence(call, result)
            "removeGeofence" -> removeGeofence(call, result)
            "hasBackgroundPermission" -> result.success(hasBackgroundLocationPermission())
            "isIgnoringBatteryOptimizations" -> result.success(isIgnoringBatteryOptimizations())
            "openBatteryOptimizationSettings" -> {
                openBatteryOptimizationSettings()
                result.success(true)
            }
            "consumeLaunchReminderId" -> {
                val id = initialLaunchReminderId
                initialLaunchReminderId = null
                result.success(id)
            }
            else -> result.notImplemented()
        }
    }

    private fun hasForegroundLocationPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasBackgroundLocationPermission(): Boolean {
        if (!hasForegroundLocationPermission()) {
            return false
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return true
        }
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_BACKGROUND_LOCATION,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return true
        }
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    private fun openBatteryOptimizationSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } else {
            val intent = Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", packageName, null),
            )
            startActivity(intent)
        }
    }

    private fun registerGeofence(call: MethodCall, result: MethodChannel.Result) {
        if (!hasBackgroundLocationPermission()) {
            result.error(
                "PERMISSION_DENIED",
                "Allow 'All the time' background location permission to monitor geofences.",
                null,
            )
            return
        }

        val id = call.argument<String>("id")
        val lat = call.argument<Double>("latitude")
        val lng = call.argument<Double>("longitude")
        val radius = (call.argument<Double>("radiusMeters") ?: 250.0).toFloat()
        val trigger = call.argument<String>("trigger") ?: "arrive"

        if (id.isNullOrEmpty() || lat == null || lng == null) {
            result.error("INVALID_ARGS", "Missing geofence id or coordinates.", null)
            return
        }

        val transitionType = if (trigger == "depart") {
            Geofence.GEOFENCE_TRANSITION_EXIT
        } else {
            Geofence.GEOFENCE_TRANSITION_ENTER
        }

        val geofence = Geofence.Builder()
            .setRequestId(id)
            .setCircularRegion(lat, lng, radius.coerceIn(50f, 5000f))
            .setExpirationDuration(Geofence.NEVER_EXPIRE)
            .setTransitionTypes(transitionType)
            .build()

        val request = GeofencingRequest.Builder()
            .setInitialTrigger(0)
            .addGeofence(geofence)
            .build()

        try {
            geofencingClient.addGeofences(request, geofencePendingIntent)
                .addOnSuccessListener { result.success(true) }
                .addOnFailureListener { e ->
                    result.error(
                        "GEOFENCE_REGISTER_FAILED",
                        e.localizedMessage ?: "Failed to register geofence.",
                        null,
                    )
                }
        } catch (e: SecurityException) {
            result.error("PERMISSION_DENIED", e.localizedMessage, null)
        }
    }

    private fun removeGeofence(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("id")
        if (id.isNullOrEmpty()) {
            result.error("INVALID_ARGS", "Missing geofence id.", null)
            return
        }
        geofencingClient.removeGeofences(listOf(id))
            .addOnSuccessListener { result.success(true) }
            .addOnFailureListener { e ->
                result.error(
                    "GEOFENCE_REMOVE_FAILED",
                    e.localizedMessage ?: "Failed to remove geofence.",
                    null,
                )
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val reminderId =
            intent.getStringExtra(GeofenceBroadcastReceiver.EXTRA_REMINDER_ID)
        if (!reminderId.isNullOrEmpty()) {
            initialLaunchReminderId = reminderId
        }
    }

    companion object {
        private const val METHOD_CHANNEL = "com.example.awareva_app/geofencing"
        private const val EVENT_CHANNEL = "com.example.awareva_app/geofence_events"
    }
}
