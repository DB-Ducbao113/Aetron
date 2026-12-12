package android.content
import android.hardware.SensorManager
open class Context {
    val manager = SensorManager()
    fun getSystemService(name: String): Any = manager
    companion object { const val SENSOR_SERVICE = "sensor" }
}
