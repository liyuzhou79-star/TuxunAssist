package com.tuxunassist.android

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.view.accessibility.AccessibilityEvent

/**
 * Accessibility service used only to dispatch gestures the user has
 * explicitly agreed to. It does not read window content
 * (canRetrieveWindowContent is false in the service config).
 */
class AssistAccessibilityService : AccessibilityService() {
    companion object {
        @Volatile
        var instance: AssistAccessibilityService? = null
    }

    override fun onServiceConnected() {
        instance = this
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        // Intentionally empty: the spike does not inspect other apps.
    }

    override fun onInterrupt() {
    }

    /** One test tap at the centre of the screen. Returns dispatch result. */
    fun dispatchTestTap(): Boolean {
        val metrics = resources.displayMetrics
        return dispatchTap(
            metrics.widthPixels / 2f, metrics.heightPixels / 2f
        )
    }

    /** System keys for the controller quick-action bar (v0.4.5). */
    fun dispatchKey(key: String): Boolean {
        val action = when (key) {
            "back" -> GLOBAL_ACTION_BACK
            "home" -> GLOBAL_ACTION_HOME
            "recents" -> GLOBAL_ACTION_RECENTS
            else -> return false
        }
        return performGlobalAction(action)
    }

    /** Tap at absolute pixel coordinates. */
    fun dispatchTap(x: Float, y: Float): Boolean {
        val path = Path().apply { moveTo(x, y) }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 80))
            .build()
        return dispatchGesture(gesture, null, null)
    }

    /** Straight swipe between two absolute pixel points. */
    fun dispatchSwipe(
        x1: Float,
        y1: Float,
        x2: Float,
        y2: Float,
        durationMs: Long
    ): Boolean {
        val path = Path().apply {
            moveTo(x1, y1)
            lineTo(x2, y2)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(
                GestureDescription.StrokeDescription(
                    path, 0, durationMs.coerceIn(50, 2000)
                )
            )
            .build()
        return dispatchGesture(gesture, null, null)
    }
}
