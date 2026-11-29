package com.kulmis.salaad.sensors

import com.kulmis.salaad.sensors.CompassSource.Kind
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** The Qibla compass didn't move on a Tecno phone (compass, no gyroscope). */
class CompassSourceTest {
    @Test fun tecnoStyleNoGyroUsesAccelerometerAndMagnetometer() =
        assertEquals(Kind.ACCEL_MAG, CompassSource.choose(hasRotationVector = true, hasGyro = false, hasAccel = true, hasMag = true))

    @Test fun phoneWithGyroUsesTheFusedRotationVector() =
        assertEquals(Kind.ROTATION_VECTOR, CompassSource.choose(hasRotationVector = true, hasGyro = true, hasAccel = true, hasMag = true))

    @Test fun noRotationVectorUsesAccelerometerAndMagnetometer() =
        assertEquals(Kind.ACCEL_MAG, CompassSource.choose(hasRotationVector = false, hasGyro = false, hasAccel = true, hasMag = true))

    @Test fun onlyARotationVectorStillTriesIt() =
        assertEquals(Kind.ROTATION_VECTOR, CompassSource.choose(hasRotationVector = true, hasGyro = false, hasAccel = true, hasMag = false))

    @Test fun noMagnetometerAndNoRotationVectorMeansNoCompass() =
        assertEquals(Kind.NONE, CompassSource.choose(hasRotationVector = false, hasGyro = true, hasAccel = true, hasMag = false))

    @Test fun silentRotationVectorFallsBack() {
        assertTrue(CompassSource.rotationVectorSilent(0))
        assertFalse(CompassSource.rotationVectorSilent(3))
    }
}
