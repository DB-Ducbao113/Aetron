package android.os
object Build { object VERSION { const val SDK_INT = 100 }; object VERSION_CODES { const val Q = 29 } }
class Looper { companion object { fun getMainLooper() = Looper() } }
class Handler(looper: Looper) {
    fun post(action: () -> Unit) { queue.add(action) }
    companion object { val queue = mutableListOf<() -> Unit>(); fun drain() { val pending = queue.toList(); queue.clear(); pending.forEach { it() } } }
}
object SystemClock { fun elapsedRealtime(): Long = 0 }
