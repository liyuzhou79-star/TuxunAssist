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
import android.view.MotionEvent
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
        const val ACTION_OVERLAY_FACE = "com.tuxunassist.OVERLAY_FACE"
        const val EXTRA_OVERLAY_PAUSED = "overlayPaused"

        /** Native input freeze (v0.6.205): set synchronously by
         *  the floating bar's tap, before any Dart code runs —
         *  while set, the dispatch bridge entries refuse and
         *  [latestFrameInfo] reads empty, so from the owner's
         *  tap onward no remote gesture can land and no new
         *  frame leaves. Dart clears it (bridge) when the stop
         *  menu resolves; the service's onDestroy also clears
         *  it, so it can never outlive the session. */
        @Volatile
        var inputFrozen = false

        /** The floating bar asked Dart to open the stop menu
         *  (v0.6.205): read via captureStatus, consumed exactly
         *  once by the takeStopMenuRequest bridge call. */
        @Volatile
        var stopMenuPending = false

        /** Roughly every 15th source frame is converted to JPEG (~2-4 fps
         *  at typical refresh), which keeps LAN traffic modest. */
        private const val FRAME_EVERY = 15

        /** Info map of the latest JPEG frame, for the Dart session layer. */
        fun latestFrameInfo(): Map<String, Any?> {
            // Frozen by the floating bar's tap (v0.6.205): no
            // new frame leaves from the tap onward, without
            // waiting for Dart's pump to notice.
            if (inputFrozen) {
                return mapOf(
                    "jpeg" to null,
                    "width" to 0,
                    "height" to 0,
                    "frames" to frameCount
                )
            }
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
    private var overlayParams: WindowManager.LayoutParams? = null

    /** Dragged bar position for this session (v0.6.205): set
     *  on a drag's release (after the edge snap), applied when
     *  the bar is (re)shown, cleared in onDestroy so the next
     *  session starts at the default top-centre. */
    private var overlayX: Int? = null
    private var overlayY: Int? = null
    private var overlayAnchored = false
    private var overlayPausedFace = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopReason = "user"
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == ACTION_OVERLAY_FACE) {
            // Face change only (v0.6.205): never fall through
            // to the capture-start path below, which would read
            // this intent as a (tokenless) capture request and
            // stop the service.
            setOverlayPausedFace(
                intent.getBooleanExtra(EXTRA_OVERLAY_PAUSED, false)
            )
            return START_STICKY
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
                text = if (overlayPausedFace) "已暂停 · 点按恢复" else "正在共享 · 点此断开"
                setTextColor(Color.WHITE)
                textSize = 14f
                setPadding(
                    (24 * density).toInt(), (14 * density).toInt(),
                    (24 * density).toInt(), (14 * density).toInt()
                )
                background = GradientDrawable().apply {
                    setColor(
                        if (overlayPausedFace) Color.rgb(66, 66, 66)
                        else Color.rgb(179, 38, 30)
                    )
                    cornerRadius = 999f * density
                }
            }
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
                PixelFormat.TRANSLUCENT
            ).apply {
                val savedX = overlayX
                val savedY = overlayY
                if (savedX != null && savedY != null) {
                    gravity = Gravity.TOP or Gravity.START
                    x = savedX
                    y = savedY
                    overlayAnchored = true
                } else {
                    gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
                    y = (24 * density).toInt()
                    overlayAnchored = false
                }
            }
            // Tap vs drag (v0.6.205): a tap opens the stop menu
            // (freeze first — see onOverlayTap); a drag past
            // 10dp repositions the bar, snapping to the nearer
            // edge on release. Before v0.6.205 a tap stopped
            // the capture directly through ACTION_STOP.
            label.setOnTouchListener(
                OverlayTouchListener(wm, label, params, density)
            )
            wm.addView(label, params)
            overlayView = label
            overlayParams = params
        } catch (e: Exception) {
            // Overlay is an enhancement only; never break capture for it.
            overlayView = null
            overlayParams = null
        }
    }

    /** Floating bar tap (v0.6.205): freeze FIRST, synchronously
     *  — from this line the dispatch bridge refuses and frames
     *  read empty — then flag the menu request for Dart and
     *  bring the app forward so the menu has a surface. The
     *  session itself is untouched; Dart's stop menu decides
     *  what happens next (pause / end / continue). */
    private fun onOverlayTap() {
        inputFrozen = true
        stopMenuPending = true
        try {
            startActivity(
                Intent(this, MainActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                    )
                }
            )
        } catch (e: Exception) {
            // The pending flag still reaches Dart on its next
            // captureStatus poll whenever the app comes forward.
        }
    }

    /** Switches the bar's face (v0.6.205): paused reads
     *  已暂停 · 点按恢复 on dark grey; live reads 正在共享 · 点此断开
     *  on the established red. Driven from Dart through
     *  ACTION_OVERLAY_FACE, from the same owner-pause state
     *  that drives the wire message — one source, no drift. */
    private fun setOverlayPausedFace(paused: Boolean) {
        overlayPausedFace = paused
        val label = overlayView as? TextView ?: return
        label.text = if (paused) "已暂停 · 点按恢复" else "正在共享 · 点此断开"
        (label.background as? GradientDrawable)?.setColor(
            if (paused) Color.rgb(66, 66, 66) else Color.rgb(179, 38, 30)
        )
    }

    /** Tap-vs-drag handling for the floating bar (v0.6.205):
     *  movement past 10dp is a drag — the bar follows, clamped
     *  fully on screen, and snaps to the nearer horizontal
     *  edge on release; the position is kept for the session.
     *  Anything less is a tap. Because the whole bar is the
     *  touch target in both modes, it can never be dragged
     *  somewhere its own tap cannot reach. */
    private inner class OverlayTouchListener(
        private val wm: WindowManager,
        private val view: View,
        private val params: WindowManager.LayoutParams,
        private val density: Float
    ) : View.OnTouchListener {
        private var downRawX = 0f
        private var downRawY = 0f
        private var startX = 0
        private var startY = 0
        private var dragging = false

        override fun onTouch(v: View, event: MotionEvent): Boolean {
            val metrics = resources.displayMetrics
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    if (!overlayAnchored) {
                        // Convert the centred default into a
                        // START-anchored absolute position, so
                        // drags and later shows share one
                        // coordinate system.
                        params.x =
                            (metrics.widthPixels - v.width) / 2 + params.x
                        params.gravity = Gravity.TOP or Gravity.START
                        overlayAnchored = true
                    }
                    startX = params.x
                    startY = params.y
                    dragging = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = event.rawX - downRawX
                    val dy = event.rawY - downRawY
                    if (!dragging &&
                        (Math.abs(dx) > 10 * density ||
                            Math.abs(dy) > 10 * density)
                    ) {
                        dragging = true
                    }
                    if (dragging) {
                        params.x = (startX + dx).toInt().coerceIn(
                            0, Math.max(0, metrics.widthPixels - v.width)
                        )
                        params.y = (startY + dy).toInt().coerceIn(
                            0, Math.max(0, metrics.heightPixels - v.height)
                        )
                        try {
                            wm.updateViewLayout(view, params)
                        } catch (e: Exception) {
                            // Bar already detached; the drag ends.
                        }
                    }
                }
                MotionEvent.ACTION_UP -> {
                    if (dragging) {
                        val maxX =
                            Math.max(0, metrics.widthPixels - v.width)
                        params.x =
                            if (params.x + v.width / 2 <
                                metrics.widthPixels / 2
                            ) 0 else maxX
                        try {
                            wm.updateViewLayout(view, params)
                        } catch (e: Exception) {
                            // Bar already detached.
                        }
                        overlayX = params.x
                        overlayY = params.y
                        dragging = false
                    } else {
                        onOverlayTap()
                    }
                }
                MotionEvent.ACTION_CANCEL -> {
                    dragging = false
                }
            }
            return true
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
        overlayParams = null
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
        // The stop-menu state dies with the session (v0.6.205):
        // the freeze and the menu request must never leak into
        // a later session, and the dragged position resets to
        // the default for the next one.
        inputFrozen = false
        stopMenuPending = false
        overlayX = null
        overlayY = null
        overlayPausedFace = false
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
