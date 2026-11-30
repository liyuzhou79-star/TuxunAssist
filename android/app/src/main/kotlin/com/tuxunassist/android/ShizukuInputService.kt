package com.tuxunassist.android

import android.os.Binder
import android.os.IBinder
import android.os.Parcel
import android.os.SystemClock
import android.view.InputDevice
import android.view.MotionEvent
import org.lsposed.hiddenapibypass.HiddenApiBypass
import kotlin.system.exitProcess

/**
 * Shizuku user service: injects taps/swipes through the system's
 * IInputManager as the shell user, which lands more reliably than
 * accessibility gestures. Plain Binder protocol (no AIDL build step):
 * the client writes the interface token plus float arguments and reads
 * back a boolean. Only ever bound after the device owner authorized
 * this app inside Shizuku; every failure returns false so the caller
 * can fall back to the accessibility path.
 */
object ShizukuInputProtocol {
    const val DESCRIPTOR = "com.tuxunassist.android.IShizukuInput"
    const val TRANSACTION_TAP = IBinder.FIRST_CALL_TRANSACTION + 0
    const val TRANSACTION_SWIPE = IBinder.FIRST_CALL_TRANSACTION + 1
    const val TRANSACTION_KEY = IBinder.FIRST_CALL_TRANSACTION + 2

    /** Shizuku calls this transaction code to tear the service down. */
    const val TRANSACTION_DESTROY = 16777114
}

/** Client-side proxy used by MainActivity. */
class ShizukuInputProxy(private val remote: IBinder) {

    fun tap(x: Float, y: Float): Boolean {
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        return try {
            data.writeInterfaceToken(ShizukuInputProtocol.DESCRIPTOR)
            data.writeFloat(x)
            data.writeFloat(y)
            remote.transact(ShizukuInputProtocol.TRANSACTION_TAP, data, reply, 0)
            reply.readException()
            reply.readInt() != 0
        } catch (e: Exception) {
            false
        } finally {
            data.recycle()
            reply.recycle()
        }
    }

    fun key(keyCode: Int): Boolean {
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        return try {
            data.writeInterfaceToken(ShizukuInputProtocol.DESCRIPTOR)
            data.writeInt(keyCode)
            remote.transact(ShizukuInputProtocol.TRANSACTION_KEY, data, reply, 0)
            reply.readException()
            reply.readInt() != 0
        } catch (e: Exception) {
            false
        } finally {
            data.recycle()
            reply.recycle()
        }
    }

    fun swipe(
        x1: Float,
        y1: Float,
        x2: Float,
        y2: Float,
        durationMs: Long
    ): Boolean {
        val data = Parcel.obtain()
        val reply = Parcel.obtain()
        return try {
            data.writeInterfaceToken(ShizukuInputProtocol.DESCRIPTOR)
            data.writeFloat(x1)
            data.writeFloat(y1)
            data.writeFloat(x2)
            data.writeFloat(y2)
            data.writeLong(durationMs)
            remote.transact(ShizukuInputProtocol.TRANSACTION_SWIPE, data, reply, 0)
            reply.readException()
            reply.readInt() != 0
        } catch (e: Exception) {
            false
        } finally {
            data.recycle()
            reply.recycle()
        }
    }
}

class ShizukuInputService : Binder() {

    init {
        try {
            HiddenApiBypass.addHiddenApiExemptions("")
        } catch (e: Exception) {
            // Reflection below may still work without exemptions.
        }
        attachInterface(null, ShizukuInputProtocol.DESCRIPTOR)
    }

    override fun onTransact(
        code: Int,
        data: Parcel,
        reply: Parcel?,
        flags: Int
    ): Boolean {
        return when (code) {
            ShizukuInputProtocol.TRANSACTION_TAP -> {
                data.enforceInterface(ShizukuInputProtocol.DESCRIPTOR)
                val ok = tap(data.readFloat(), data.readFloat())
                reply?.writeNoException()
                reply?.writeInt(if (ok) 1 else 0)
                true
            }
            ShizukuInputProtocol.TRANSACTION_SWIPE -> {
                data.enforceInterface(ShizukuInputProtocol.DESCRIPTOR)
                val ok = swipe(
                    data.readFloat(),
                    data.readFloat(),
                    data.readFloat(),
                    data.readFloat(),
                    data.readLong()
                )
                reply?.writeNoException()
                reply?.writeInt(if (ok) 1 else 0)
                true
            }
            ShizukuInputProtocol.TRANSACTION_KEY -> {
                data.enforceInterface(ShizukuInputProtocol.DESCRIPTOR)
                val ok = keyEvent(data.readInt())
                reply?.writeNoException()
                reply?.writeInt(if (ok) 1 else 0)
                true
            }
            ShizukuInputProtocol.TRANSACTION_DESTROY -> {
                exitProcess(0)
                true
            }
            else -> super.onTransact(code, data, reply, flags)
        }
    }

    private fun inject(event: android.view.InputEvent): Boolean {
        return try {
            val getService = Class.forName("android.os.ServiceManager")
                .getMethod("getService", String::class.java)
            val binder = getService.invoke(null, "input") as IBinder
            val stub = Class.forName("android.hardware.input.IInputManager\$Stub")
            val manager = stub
                .getMethod("asInterface", IBinder::class.java)
                .invoke(null, binder)
            // The declared parameter type is InputEvent; looking the
            // method up with MotionEvent::class.java finds nothing and
            // every injection silently failed (latent v0.4.0 bug, fixed
            // in v0.4.5 while adding key injection).
            val injectMethod = manager.javaClass.getMethod(
                "injectInputEvent",
                android.view.InputEvent::class.java,
                Integer.TYPE
            )
            injectMethod.invoke(manager, event, 0) as? Boolean ?: false
        } catch (e: Exception) {
            false
        }
    }

    private fun keyEvent(keyCode: Int): Boolean {
        val now = SystemClock.uptimeMillis()
        val down = android.view.KeyEvent(
            now, now, android.view.KeyEvent.ACTION_DOWN, keyCode, 0
        ).apply { source = InputDevice.SOURCE_KEYBOARD }
        val up = android.view.KeyEvent(
            now, now + 40, android.view.KeyEvent.ACTION_UP, keyCode, 0
        ).apply { source = InputDevice.SOURCE_KEYBOARD }
        return inject(down) && inject(up)
    }

    private fun event(time: Long, action: Int, x: Float, y: Float): MotionEvent {
        return MotionEvent.obtain(time, time, action, x, y, 0).apply {
            source = InputDevice.SOURCE_TOUCHSCREEN
        }
    }

    private fun tap(x: Float, y: Float): Boolean {
        val now = SystemClock.uptimeMillis()
        val down = event(now, MotionEvent.ACTION_DOWN, x, y)
        val up = event(now + 60, MotionEvent.ACTION_UP, x, y)
        val ok = inject(down) && inject(up)
        down.recycle()
        up.recycle()
        return ok
    }

    private fun swipe(
        x1: Float,
        y1: Float,
        x2: Float,
        y2: Float,
        durationMs: Long
    ): Boolean {
        // Same 50..2000 domain as the other two injection tiers
        // (v0.6.122): an out-of-range duration from the wire must
        // not stretch the step sleeps and stall the caller's
        // single dispatch thread.
        val dur = durationMs.coerceIn(50, 2000)
        val start = SystemClock.uptimeMillis()
        val steps = 10
        var ok = true
        val down = event(start, MotionEvent.ACTION_DOWN, x1, y1)
        ok = inject(down) && ok
        down.recycle()
        for (i in 1 until steps) {
            val t = i.toFloat() / steps
            val move = event(
                start + dur * i / steps,
                MotionEvent.ACTION_MOVE,
                x1 + (x2 - x1) * t,
                y1 + (y2 - y1) * t
            )
            ok = inject(move) && ok
            move.recycle()
            SystemClock.sleep((dur / steps).coerceAtLeast(1))
        }
        val up = event(start + dur, MotionEvent.ACTION_UP, x2, y2)
        ok = inject(up) && ok
        up.recycle()
        return ok
    }
}
