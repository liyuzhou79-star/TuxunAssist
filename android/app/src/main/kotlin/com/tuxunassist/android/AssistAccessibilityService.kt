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
        val path = Path().apply {
            moveTo(metrics.widthPixels / 2f, metrics.heightPixels / 2f)
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, 80))
            .build()
        return dispatchGesture(gesture, null, null)
    }
}
