package android.hardware
class Sensor { companion object { const val TYPE_STEP_COUNTER = 1; const val TYPE_STEP_DETECTOR = 2 } }
class SensorEvent(val values: FloatArray, val timestamp: Long)
interface SensorEventListener { fun onSensorChanged(event: SensorEvent?); fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) }
class SensorManager {
    val listeners = mutableListOf<SensorEventListener>()
    fun getDefaultSensor(type: Int): Sensor = Sensor()
    fun registerListener(listener: SensorEventListener, sensor: Sensor, delay: Int): Boolean { listeners.add(listener); return true }
    fun unregisterListener(listener: SensorEventListener) {}
    companion object { const val SENSOR_DELAY_FASTEST = 0 }
}
