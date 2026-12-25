import android.content.Context
import android.hardware.SensorEvent
import android.os.Handler
import com.aetron.app.StepSensorHandler
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel

fun main() {
    val context = Context()
    val bridge = StepSensorHandler(context, object : BinaryMessenger {})
    val old = mutableListOf<Any?>()
    val fresh = mutableListOf<Any?>()
    bridge.onListen(null, object : EventChannel.EventSink { override fun success(value: Any?) { old.add(value) } })
    val previous = context.manager.listeners.last()
    previous.onSensorChanged(SensorEvent(floatArrayOf(100f), 0))
    bridge.onCancel(null)
    bridge.onListen(null, object : EventChannel.EventSink { override fun success(value: Any?) { fresh.add(value) } })
    val current = context.manager.listeners.last()
    previous.onSensorChanged(SensorEvent(floatArrayOf(101f), 0))
    current.onSensorChanged(SensorEvent(floatArrayOf(110f), 0))
    Handler.drain()
    check(old.isEmpty() && fresh.size == 1)
    val payload = fresh.single() as Map<*, *>
    check(payload["rawSteps"] == 110 && payload["source"] == "androidStepCounter" && payload["timestampMs"] is Long)
    val replacement = mutableListOf<Any?>()
    current.onSensorChanged(SensorEvent(floatArrayOf(111f), 0))
    bridge.onListen(null, object : EventChannel.EventSink { override fun success(value: Any?) { replacement.add(value) } })
    current.onSensorChanged(SensorEvent(floatArrayOf(111f), 0))
    context.manager.listeners.last().onSensorChanged(SensorEvent(floatArrayOf(112f), 0))
    Handler.drain()
    check(fresh.size == 1 && (replacement.single() as Map<*, *>)["rawSteps"] == 112)
    println("PASS Android actual handler: queued old and late old producer dropped; fresh payload retained")
}
