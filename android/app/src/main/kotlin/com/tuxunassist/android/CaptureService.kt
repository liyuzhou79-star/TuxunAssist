package com.tuxunassist.android

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.app.PendingIntent
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.TextView
import android.os.Build
import android.os.IBinder
import android.util.Base64
import androidx.core.app.NotificationCompat
import java.io.ByteArrayOutputStream

/**
 * Foreground capture service for the spike: proves MediaProjection capture
 * works by counting frames from a virtual display. Frames are discarded,
 * never stored or sent anywhere.
 */
class CaptureService : Service() {
    companion object {
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_DATA = "data"

        @Volatile
        var running = false

        @Volatile
        var frameCount = 0

        /** Why capture stopped: "user" (notification / floating bar) or
         *  "revoked" (system revoked the projection). Null while running
         *  or when the stop did not come through either path. */
        @Volatile
        var stopReason: String? = null

        /** Output width (px) for streamed JPEG frames; set from Settings
         *  (480 / 540 / 720) via the bridge before capture starts. */
        @Volatile
        var targetWidth = 540

        /** One converted frame, published atomically (v0.6.107):
         *  the JPEG bytes and their dimensions travel as a single
         *  immutable object, so a reader can never pair a frame
         *  with another frame's size. The previous publication
         *  (three separate volatile fields) was only consistent
         *  because the image callback and the bridge read happened
         *  to share the main looper — an assumption nothing stated
         *  or enforced. [frames] is the conversion-time frame
         *  count, which is what the Dart pump's dedupe wants. */
        class FrameData(
            val jpeg: ByteArray,
            val width: Int,
            val height: Int,
            val frames: Int
        )

        /** Latest converted frame, or null before the first one. */
        @Volatile
        var latestFrame: FrameData? = null

        const val ACTION_STOP = "com.tuxunassist.STOP_CAPTURE"

        /** Roughly every 15th source frame is converted to JPEG (~2-4 fps
         *  at typical refresh), which keeps LAN traffic modest. */
        private const val FRAME_EVERY = 15

        /** Info map of the latest JPEG frame, for the Dart session layer. */
        fun latestFrameInfo(): Map<String, Any?> {
            val f = latestFrame
            return mapOf(
                "jpeg" to (f?.let { Base64.encodeToString(it.jpeg, Base64.NO_WRAP) }),
                "width" to (f?.width ?: 0),
                "height" to (f?.height ?: 0),
                "frames" to (f?.frames ?: frameCount)
            )
        }
    }

    private var projection: MediaProjection? = null
    private var projectionCallback: MediaProjection.Callback? = null
    private var reader: ImageReader? = null
    private var display: VirtualDisplay? = null
    private var overlayView: View? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopReason = "user"
            stopSelf()
            return START_NOT_STICKY
        }
        stopReason = null
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(1, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(1, notification)
        }
        val code = intent?.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
            ?: Activity.RESULT_CANCELED
        @Suppress("DEPRECATION")
        val data: Intent? = intent?.getParcelableExtra(EXTRA_DATA)
        if (data == null || code != Activity.RESULT_OK) {
            stopSelf()
            return START_NOT_STICKY
        }
        // A granted start on the already running service replaces
        // the live pipeline (reachable: a permissions-page check
        // capture left running, then a session start). Release the
        // old pipeline first, so exactly one pipeline is ever live
        // (v0.6.124); the guard lives here at the funnel, not in
        // the Dart callers.
        releaseCapturePipeline()
        // Start-failure containment (v0.6.127): the build
        // below - getMediaProjection, registerCallback,
        // ImageReader.newInstance, createVirtualDisplay - is
        // a chain of platform calls that can throw (a stale
        // or already-consumed projection token raises
        // SecurityException; a stopped projection raises on
        // createVirtualDisplay). onStartCommand runs on the
        // main thread, so an uncaught throw here is a process
        // crash that takes the session socket and the whole
        // app down with it, when all that happened is one
        // failed start. Contain it instead: release whatever
        // was half-built and stop, which lands on the Dart
        // side's existing failure shape - the session pump's
        // first tick reads running=false with stopReason
        // still null and ends the session as a plain stop.
        // stopReason deliberately stays null: the system did
        // not revoke anything, and claiming "revoked" would
        // send the session page down its restart branch for
        // a capture that never started.
        try {
            val mpm = getSystemService(MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val proj = mpm.getMediaProjection(code, data)
            projection = proj
            // Android 14+ requires a callback before createVirtualDisplay.
            val callback = object : MediaProjection.Callback() {
                override fun onStop() {
                    // Only the CURRENT projection may settle the
                    // service: a replaced projection's late onStop must
                    // not stamp "revoked" onto — or stop — its healthy
                    // successor. Its callback is also unregistered at
                    // replacement time; this identity check is the
                    // second line of defence (v0.6.124).
                    if (projection !== proj) return
                    // The system revoked the projection (not a user stop):
                    // remember the reason so the session page can offer a
                    // restart instead of ending silently.
                    if (stopReason == null) stopReason = "revoked"
                    stopSelf()
                }
            }
            projectionCallback = callback
            proj.registerCallback(callback, null)
            val metrics = resources.displayMetrics
            val width = 720
            val height = (720f * metrics.heightPixels / metrics.widthPixels)
                .toInt().coerceAtLeast(720)
            val imgReader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
            reader = imgReader
            imgReader.setOnImageAvailableListener({ r ->
                val image = r.acquireLatestImage()
                if (image != null) {
                    frameCount++
                    if (frameCount % FRAME_EVERY == 0) {
                        try {
                            val plane = image.planes[0]
                            val buffer = plane.buffer
                            val pixelStride = plane.pixelStride
                            val rowStride = plane.rowStride
                            val rowPadding = rowStride - pixelStride * width
                            val full = Bitmap.createBitmap(
                                width + rowPadding / pixelStride, height,
                                Bitmap.Config.ARGB_8888
                            )
                            full.copyPixelsFromBuffer(buffer)
                            val cropped = Bitmap.createBitmap(full, 0, 0, width, height)
                            val outW = targetWidth.coerceIn(320, width)
                            val scale = outW.toFloat() / width
                            val scaled = Bitmap.createScaledBitmap(
                                cropped, outW, (height * scale).toInt().coerceAtLeast(1), true
                            )
                            val baos = ByteArrayOutputStream()
                            scaled.compress(Bitmap.CompressFormat.JPEG, 55, baos)
                            latestFrame = FrameData(
                                baos.toByteArray(), scaled.width, scaled.height, frameCount
                            )
                            if (scaled !== cropped) scaled.recycle()
                            if (cropped !== full) cropped.recycle()
                            full.recycle()
                        } catch (e: Exception) {
                            // A failed frame conversion must never kill capture.
                        }
                    }
                    image.close()
                }
            }, null)
            display = proj.createVirtualDisplay(
                "tuxunassist",
                width,
                height,
                metrics.densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                imgReader.surface,
                null,
                null
            )
        } catch (e: Exception) {
            // Release the half-built pipeline (the funnel is
            // idempotent; fields not yet assigned are null)
            // and stop: running was never set, so the Dart
            // pump sees the plain-failure shape above.
            releaseCapturePipeline()
            stopSelf()
            return START_NOT_STICKY
        }
        running = true
        showStopOverlay()
        return START_STICKY
    }

    /** Floating stop bar (anti-abuse): while sharing, a small always-on-top
     *  bar lets the assisted user kill the session from any app. Only shown
     *  when the overlay permission was granted by the user in system
     *  settings; otherwise the in-app banner + notification remain. */
    private fun showStopOverlay() {
        if (!Settings.canDrawOverlays(this)) return
        // Idempotent (v0.6.123): a second start on the already
        // running service (the permissions-page check and a
        // session share this service) must not stack a second
        // bar and orphan the first one's reference — hide only
        // ever removes the latest view, so an overwritten bar
        // would stay on screen after capture stopped.
        if (overlayView != null) return
        // Sizes are specified in dp and converted here
        // (v0.6.134): the bar previously used raw pixels
        // (36/18 padding, 48 radius, 72 offset), which
        // rendered at about a third of the intended size on
        // ~3x-density screens - the residual v0.6.123
        // recorded but did not ride an audit version to fix.
        // Spec: 24dp horizontal / 14dp vertical padding
        // (with the 14sp line, a ~48dp tall tap target), a
        // full pill corner, 24dp top offset. textSize was
        // already in sp and is unchanged.
        val density = resources.displayMetrics.density
        try {
            val wm = getSystemService(WINDOW_SERVICE) as WindowManager
            val label = TextView(this).apply {
                text = "正在共享 · 点此断开"
                setTextColor(Color.WHITE)
                textSize = 14f
                setPadding(
                    (24 * density).toInt(), (14 * density).toInt(),
                    (24 * density).toInt(), (14 * density).toInt()
                )
                background = GradientDrawable().apply {
                    setColor(Color.rgb(179, 38, 30))
                    cornerRadius = 999f * density
                }
                setOnClickListener {
                    // Route through ACTION_STOP so the stop counts as a
                    // deliberate user stop, not a system revocation.
                    startService(
                        Intent(
                            this@CaptureService,
                            CaptureService::class.java
                        ).apply { action = ACTION_STOP }
                    )
                }
            }
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                y = (24 * density).toInt()
            }
            wm.addView(label, params)
            overlayView = label
        } catch (e: Exception) {
            // Overlay is an enhancement only; never break capture for it.
            overlayView = null
        }
    }

    private fun hideStopOverlay() {
        val view = overlayView ?: return
        try {
            (getSystemService(WINDOW_SERVICE) as WindowManager).removeView(view)
        } catch (e: Exception) {
            // already gone
        }
        overlayView = null
    }

    /** Release the live capture pipeline, if any (v0.6.124): the
     *  projection callback is unregistered FIRST, so a stop we
     *  initiate ourselves is never reported back as a system
     *  revocation; then the latest-frame slot is cleared
     *  (v0.6.126) and the display, reader and projection are
     *  released and the fields cleared, which also makes a second
     *  call a no-op. Used by onDestroy and by a re-start landing
     *  on the already running service. */
    private fun releaseCapturePipeline() {
        val proj = projection
        val callback = projectionCallback
        if (proj != null && callback != null) {
            try {
                proj.unregisterCallback(callback)
            } catch (e: Exception) {
                // Already unregistered; releasing continues.
            }
        }
        projectionCallback = null
        // The frame slot belongs to the pipeline (v0.6.126): a
        // re-start must not let the next session's pump pick up
        // the previous capture's last frame as its first frame.
        latestFrame = null
        display?.release()
        display = null
        reader?.close()
        reader = null
        projection?.stop()
        projection = null
    }

    override fun onDestroy() {
        hideStopOverlay()
        running = false
        latestFrame = null
        releaseCapturePipeline()
        super.onDestroy()
    }



    private fun buildNotification(): Notification {
        val channelId = "capture"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(channelId, "屏幕共享", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val stopIntent = Intent(this, CaptureService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            this, 2, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, channelId)
            .setContentTitle("TuxunAssist 正在共享屏幕")
            .setContentText("对方正在查看您的屏幕，点“停止共享”可立刻断开")
            .setSmallIcon(android.R.drawable.presence_video_online)
            .setOngoing(true)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "停止共享", stopPending)
            .build()
    }
}
