package com.tuxunassist.android

import android.os.IBinder
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import org.lsposed.hiddenapibypass.HiddenApiBypass
import kotlin.system.exitProcess

/**
 * Shizuku user service: injects taps/swipes through the system's
 * IInputManager as the shell user, which lands more reliably than
 * accessibility gestures. Only ever bound after the device owner has
 * authorized this app inside Shizuku; every failure returns false so
 * the caller can fall back to the accessibility path.
 */
class ShizukuInputService : IShizukuInput.Stub() {

    init {
        try {
            HiddenApiBypass.addHiddenApiExemptions("")
        } catch (e: Exception) {
            // Reflection below may still work without exemptions.
        }
    }

    private fun inject(event: MotionEvent): Boolean {
        return try {
            val getService = Class.forName("android.os.ServiceManager")
                .getMethod("getService", String::class.java)
            val binder = getService.invoke(null, "input") as IBinder
            val stub = Class.forName("android.hardware.input.IInputManager\$Stub")
            val manager = stub
                .getMethod("asInterface", IBinder::class.java)
                .invoke(null, binder)
            val injectMethod = manager.javaClass.getMethod(
                "injectInputEvent",
                MotionEvent::class.java,
                Int::class.javaPrimitiveType
            )
            injectMethod.invoke(manager, event, 0) as? Boolean ?: false
        } catch (e: Exception) {
            false
        }
    }

    private fun event(time: Long, action: Int, x: Float, y: Float): MotionEvent {
        return MotionEvent.obtain(time, time, action, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
    }

    override fun tap(x: Float, y: Float): Boolean {
        val now = SystemClock.uptimeMillis()
        val down = event(now, MotionEvent.ACTION_DOWN, x, y)
        val up = event(now + 60, MotionEvent.ACTION_UP, x, y)
        val ok = inject(down) && inject(up)
        down.recycle()
        up.recycle()
        return ok
    }

    override fun swipe(
        x1: Float,
        y1: Float,
        x2: Float,
        y2: Float,
        durationMs: Long
    ): Boolean {
        val start = SystemClock.uptimeMillis()
        val steps = 10
        var ok = true
        val down = event(start, MotionEvent.ACTION_DOWN, x1, y1)
        ok = inject(down) && ok
        down.recycle()
        for (i in 1 until steps) {
            val t = i.toFloat() / steps
            val move = event(
                start + durationMs * i / steps,
                MotionEvent.ACTION_MOVE,
                x1 + (x2 - x1) * t,
                y1 + (y2 - y1) * t
            )
            ok = inject(move) && ok
            move.recycle()
            SystemClock.sleep((durationMs / steps).coerceAtLeast(1))
        }
        val up = event(start + durationMs, MotionEvent.ACTION_UP, x2, y2)
        ok = inject(up) && ok
        up.recycle()
        return ok
    }

    override fun destroy() {
        exitProcess(0)
    }
}
