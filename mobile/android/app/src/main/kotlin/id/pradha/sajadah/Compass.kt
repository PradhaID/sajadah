package id.pradha.sajadah

import android.app.Activity
import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

/// Where the top of the screen points, in degrees from true north. Listens only while the qibla screen does.
class Compass(private val activity: Activity) : EventChannel.StreamHandler {
    private val manager = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var listener: SensorEventListener? = null

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        onCancel(null)
        // The first joins gyroscope, gravity and magnet, and is steadier; the second does without a gyroscope.
        val sensor = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            ?: manager.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
            ?: return sink.error("none", null, null)
        val place = arguments as Map<*, *>
        // A compass points to magnetic north; this is how far that is from true north here and today.
        val declination = GeomagneticField(
            (place["lat"] as Double).toFloat(), (place["lng"] as Double).toFloat(), 0f, System.currentTimeMillis(),
        ).declination
        val raw = FloatArray(9)
        val turned = FloatArray(9)
        val angles = FloatArray(3)
        var magnet = SensorManager.SENSOR_STATUS_ACCURACY_HIGH
        val l = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                if (e.sensor.type == Sensor.TYPE_MAGNETIC_FIELD) {
                    magnet = e.accuracy
                    return
                }
                // Some phones give more than the four values the next call accepts.
                SensorManager.getRotationMatrixFromVector(raw, if (e.values.size > 4) e.values.copyOf(4) else e.values)
                @Suppress("DEPRECATION")
                val (x, y) = when (activity.windowManager.defaultDisplay.rotation) {
                    Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
                    Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
                    Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
                    else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
                }
                SensorManager.remapCoordinateSystem(raw, x, y, turned)
                SensorManager.getOrientation(turned, angles)
                val heading = (Math.toDegrees(angles[0].toDouble()) + declination + 360) % 360
                sink.success(
                    mapOf(
                        "heading" to heading,
                        "weak" to (magnet <= SensorManager.SENSOR_STATUS_ACCURACY_LOW),
                        "flat" to (abs(raw[8]) > 0.7f), // less than 45° of tilt
                    ),
                )
            }

            override fun onAccuracyChanged(s: Sensor, accuracy: Int) {
                if (s.type == Sensor.TYPE_MAGNETIC_FIELD) magnet = accuracy
            }
        }
        if (!manager.registerListener(l, sensor, SensorManager.SENSOR_DELAY_UI)) return sink.error("none", null, null)
        // Only to know whether it needs calibrating.
        manager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)?.let { manager.registerListener(l, it, SensorManager.SENSOR_DELAY_UI) }
        listener = l
    }

    override fun onCancel(arguments: Any?) {
        listener?.let { manager.unregisterListener(it) }
        listener = null
    }
}
