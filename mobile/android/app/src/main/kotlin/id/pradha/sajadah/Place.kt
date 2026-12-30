package id.pradha.sajadah

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import kotlin.concurrent.thread

/// The phone's approximate position and the name of the place, for prayer times. Only while the app is open, and never in the
/// background. Uses Android's own LocationManager and Geocoder, so no extra library is needed.
class Place(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val main = Handler(Looper.getMainLooper())
    private val manager = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private var waiting: MethodChannel.Result? = null
    private var stop: (() -> Unit)? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Whether the reader already allowed it, so that opening the screen never asks by itself.
            "allowed" -> result.success(allowed())
            "locate" -> {
                if (waiting != null) return result.error("busy", null, null)
                waiting = result
                if (allowed()) locate() else activity.requestPermissions(PERMISSIONS, REQUEST)
            }
            "name" -> name(call.argument<Double>("lat")!!, call.argument<Double>("lng")!!, call.argument<String>("lang")!!, result)
            else -> result.notImplemented()
        }
    }

    fun onPermission(code: Int) {
        if (code != REQUEST || waiting == null) return
        if (allowed()) locate() else fail("denied")
    }

    fun close() {
        stop?.invoke()
        waiting = null
    }

    private fun allowed() = PERMISSIONS.any { activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    private fun fail(code: String) {
        val r = waiting
        waiting = null
        r?.error(code, null, null)
    }

    /// Listens to every source that is on, and answers with the best position: at once when it is good, otherwise a few
    /// seconds after the first one. Without any, the last position the phone knows from the past hours.
    private fun locate() {
        val on = manager.getProviders(true).filter { it != LocationManager.PASSIVE_PROVIDER }
        if (on.isEmpty()) return fail("off")
        var best: Location? = null
        var grace = false
        lateinit var listener: LocationListener
        fun finish() {
            stop?.invoke()
            val l = best ?: last(on) ?: return fail("timeout")
            val r = waiting
            waiting = null
            r?.success(mapOf("lat" to l.latitude, "lng" to l.longitude))
        }
        val timeout = Runnable { finish() }
        listener = object : LocationListener {
            override fun onLocationChanged(l: Location) {
                if (waiting == null) return
                if (best == null || l.accuracy < best!!.accuracy) best = l
                if (l.accuracy <= GOOD) return finish()
                if (!grace) {
                    grace = true
                    main.removeCallbacks(timeout)
                    main.postDelayed(timeout, 6_000)
                }
            }

            // Android before 11 calls these, and has no body for them.
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Android before 10 calls it")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        stop = {
            main.removeCallbacks(timeout)
            manager.removeUpdates(listener)
            stop = null
        }
        main.postDelayed(timeout, 30_000)
        var asked = 0
        for (p in on) {
            try {
                manager.requestLocationUpdates(p, 0L, 0f, listener, Looper.getMainLooper())
                asked++
            } catch (e: SecurityException) {
                // Before Android 12, GPS needs the precise permission, which the app never asks for.
            }
        }
        if (asked == 0) finish()
    }

    private fun last(on: List<String>): Location? = on.mapNotNull {
        try {
            manager.getLastKnownLocation(it)
        } catch (e: SecurityException) {
            null
        }
    }.filter { System.currentTimeMillis() - it.time < 6 * 3600_000L }.maxByOrNull { it.time }

    /// Asks Android's geocoder, which looks the position up online (on most phones at Google).
    private fun name(lat: Double, lng: Double, lang: String, result: MethodChannel.Result) {
        if (!Geocoder.isPresent()) return result.success(null)
        thread {
            val found = try {
                @Suppress("DEPRECATION")
                Geocoder(activity, Locale(lang)).getFromLocation(lat, lng, 5)
            } catch (e: Exception) {
                null
            }.orEmpty()
            // The first answer is the closest; the others fill in what it leaves out.
            fun first(pick: (android.location.Address) -> String?) = found.firstNotNullOfOrNull { a -> pick(a)?.takeIf { it.isNotBlank() } }
            val out = if (found.isEmpty()) null else mapOf(
                "district" to first { it.locality },
                "city" to first { it.subAdminArea },
                "province" to first { it.adminArea },
                "country" to first { it.countryCode },
            )
            main.post { result.success(out) }
        }
    }

    private companion object {
        const val REQUEST = 7301
        const val GOOD = 3000f // metres; Android gives an approximate position to about 2 km
        val PERMISSIONS = arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION)
    }
}
