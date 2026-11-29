package com.kulmis.salaad.sensors

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel

/**
 * Streams true-north heading (degrees) + magnetometer accuracy to Flutter.
 * Prefers the fused ROTATION_VECTOR sensor (gyro-stabilised, no jitter) on
 * phones with a gyroscope. Without a gyroscope (Tecno, Infinix, itel and many
 * other budget phones) that "rotation vector" is often a stub that sends
 * nothing or a direction not tied to north, so those phones use accelerometer +
 * magnetometer. If the rotation vector stays silent, it switches too
 * ([CompassSource]).
 * Applies local magnetic declination so the Qibla bearing is true-north based.
 *
 * Also reports magnetic interference ("i"): when the measured field strength
 * is far from what the Earth's field should be at this place (a magnet, a
 * speaker, a laptop, a magnetic phone case or a steel table nearby), the
 * heading can't be trusted even if Android says the sensor is calibrated.
 */
class HeadingStreamHandler(private val ctx: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val sm = ctx.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null
    private var declination = 0f
    private var accuracy = SensorManager.SENSOR_STATUS_ACCURACY_MEDIUM
    private var lastEmit = 0L

    private val rotation = FloatArray(9)
    private val gravity = FloatArray(3)
    private val geomagnetic = FloatArray(3)
    private var hasGravity = false
    private var hasMag = false
    private var usingRotationVector = false
    /** Expected Earth field here (µT) and the smoothed measured strength. */
    private var expectedField = 45f
    private var fieldStrength = -1f

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        val args = arguments as? Map<*, *>
        val lat = (args?.get("lat") as? Number)?.toFloat() ?: 0f
        val lng = (args?.get("lng") as? Number)?.toFloat() ?: 0f
        val field = GeomagneticField(lat, lng, 0f, System.currentTimeMillis())
        declination = field.declination
        expectedField = field.fieldStrength / 1000f // nT -> µT
        fieldStrength = -1f

        val rv = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        val acc = sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        mag = sm.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        val gyro = sm.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
        this.acc = acc
        when (CompassSource.choose(rv != null, gyro != null, acc != null, mag != null)) {
            CompassSource.Kind.NONE -> {
                events?.error("NO_SENSOR", "This device has no compass sensor", null)
                return
            }
            CompassSource.Kind.ROTATION_VECTOR -> {
                source = "rotation-vector"
                useRotationVector(rv!!)
                // Some phones list a rotation vector that never reports: switch to
                // accelerometer + magnetometer when it stays silent.
                if (acc != null && mag != null) handler.postDelayed(watchdog, CompassSource.SILENT_MS)
            }
            CompassSource.Kind.ACCEL_MAG -> {
                source = if (rv != null) "accel+mag (no gyroscope)" else "accel+mag"
                useAccelMag()
            }
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var acc: Sensor? = null
    private var mag: Sensor? = null
    private var rvEvents = 0
    /** Which sensors the heading comes from (shown in Diagnostics). */
    private var source = ""

    private val watchdog = Runnable {
        if (sink != null && usingRotationVector && CompassSource.rotationVectorSilent(rvEvents)) {
            sm.unregisterListener(this)
            source = "accel+mag (rotation vector silent)"
            useAccelMag()
        }
    }

    private fun useRotationVector(rv: Sensor) {
        usingRotationVector = true
        rvEvents = 0
        sm.registerListener(this, rv, SensorManager.SENSOR_DELAY_GAME)
        // Magnetometer too: it reports calibration accuracy and interference.
        mag?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
    }

    private fun useAccelMag() {
        usingRotationVector = false
        hasGravity = false
        hasMag = false
        acc?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME) }
        mag?.let { sm.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME) }
    }

    override fun onCancel(arguments: Any?) {
        handler.removeCallbacks(watchdog)
        sm.unregisterListener(this)
        sink = null
        hasGravity = false
        hasMag = false
    }

    override fun onAccuracyChanged(sensor: Sensor?, acc: Int) {
        if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD) accuracy = acc
    }

    override fun onSensorChanged(e: SensorEvent) {
        when (e.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                if (!usingRotationVector) return
                rvEvents++
                SensorManager.getRotationMatrixFromVector(rotation, e.values)
                emit()
            }
            Sensor.TYPE_ACCELEROMETER -> {
                if (usingRotationVector) return
                lowPass(e.values, gravity, hasGravity); hasGravity = true
                if (hasMag && SensorManager.getRotationMatrix(rotation, null, gravity, geomagnetic)) emit()
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                val b = Math.sqrt((e.values[0] * e.values[0] + e.values[1] * e.values[1] + e.values[2] * e.values[2]).toDouble()).toFloat()
                fieldStrength = if (fieldStrength < 0) b else fieldStrength + 0.1f * (b - fieldStrength)
                if (!usingRotationVector) { lowPass(e.values, geomagnetic, hasMag); hasMag = true }
            }
        }
    }

    private fun emit() {
        val now = SystemClock.elapsedRealtime()
        if (now - lastEmit < 33) return // ~30 Hz is plenty; saves channel traffic
        lastEmit = now
        // Tilt-proof heading. getOrientation()'s azimuth is only valid with the
        // phone flat; held upright it jumps or flips 180°. Instead project the
        // device vector (0, 1, -1) ("up the screen" blended with "out of the
        // back") into the world frame and take its horizontal bearing. Flat,
        // tilted or upright all give the direction the user is facing.
        // rotation is device->world, row-major; world X = east, Y = north.
        val east = rotation[1] - rotation[2]
        val north = rotation[4] - rotation[5]
        if (Math.hypot(east.toDouble(), north.toDouble()) < 0.25) return // screen facing down: undefined
        var deg = Math.toDegrees(Math.atan2(east.toDouble(), north.toDouble())).toFloat() + declination
        deg = (deg % 360f + 360f) % 360f
        sink?.success(mapOf("h" to deg.toDouble(), "a" to accuracy, "i" to interference(), "s" to source))
    }

    /** Field strength more than 40% off the Earth's field here. */
    private fun interference(): Boolean =
        fieldStrength > 0 && (fieldStrength < expectedField * 0.6f || fieldStrength > expectedField * 1.4f)

    private fun lowPass(input: FloatArray, out: FloatArray, primed: Boolean) {
        if (!primed) { input.copyInto(out); return }
        for (i in 0..2) out[i] += 0.2f * (input[i] - out[i])
    }
}

/**
 * Which sensors give the heading. Pure rules, unit-tested (CompassSourceTest).
 */
object CompassSource {
    enum class Kind { ROTATION_VECTOR, ACCEL_MAG, NONE }

    /** A rotation vector with no event this long after starting is treated as broken. */
    const val SILENT_MS = 1500L

    fun choose(hasRotationVector: Boolean, hasGyro: Boolean, hasAccel: Boolean, hasMag: Boolean): Kind {
        val accelMag = hasAccel && hasMag
        return when {
            // Without a gyroscope the rotation vector is a stub on many budget phones.
            hasRotationVector && hasGyro -> Kind.ROTATION_VECTOR
            accelMag -> Kind.ACCEL_MAG
            hasRotationVector -> Kind.ROTATION_VECTOR // no other choice
            else -> Kind.NONE
        }
    }

    fun rotationVectorSilent(eventsSoFar: Int): Boolean = eventsSoFar == 0
}
