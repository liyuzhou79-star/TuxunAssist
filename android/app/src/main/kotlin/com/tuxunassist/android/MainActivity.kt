package com.tuxunassist.android

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.CancellationSignal
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.net.nsd.NsdManager
import android.net.wifi.WifiManager
import android.content.ComponentName
import android.content.ServiceConnection
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.IBinder
import java.io.ByteArrayOutputStream
import rikka.shizuku.Shizuku
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.net.NetworkInterface

class MainActivity : FlutterActivity() {
    private val channelName = "com.tuxunassist/bridge"
    private val nsdChannelName = "com.tuxunassist/nsd"
    private val reqCapture = 1001
    private var pendingResult: MethodChannel.Result? = null

    // 扫码报号 deep link (v0.6.203): a tuxunassist://join?ip=…
    // intent that opened (or re-surfaced) the app, held until
    // the Dart side takes it exactly once. Carries an address
    // only — no pairing code, and taking it never connects.
    private var pendingJoinLink: Map<String, Any?>? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        captureJoinLink(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        captureJoinLink(intent)
    }

    private fun captureJoinLink(intent: Intent?) {
        val data = intent?.data ?: return
        if (data.scheme != "tuxunassist" || data.host != "join") return
        val ip = data.getQueryParameter("ip") ?: return
        pendingJoinLink = mapOf(
            "ip" to ip,
            "port" to (data.getQueryParameter("port")?.toIntOrNull() ?: 0),
        )
    }

    // Text-to-speech for reading the pairing code aloud (v0.5.6).
    private var tts: android.speech.tts.TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeak: String? = null

    // NSD (mDNS) state for LAN discovery.
    private var nsdManager: NsdManager? = null
    private var registrationListener: NsdManager.RegistrationListener? = null
    private var discoveryListener: NsdManager.DiscoveryListener? = null
    private var nsdSink: EventChannel.EventSink? = null

    companion object {
        const val SERVICE_TYPE = "_tuxunassist._tcp."
        const val SESSION_PORT = 47810
    }

    /** Speak text with the system TTS engine (pairing code readout,
     *  v0.5.6). The engine initializes lazily; a request made while
     *  it warms up is spoken as soon as it is ready. Returns false
     *  only when the call itself fails. */
    private fun speakText(text: String): Boolean {
        return try {
            if (tts == null) {
                pendingSpeak = text
                tts = android.speech.tts.TextToSpeech(this) { status ->
                    if (status == android.speech.tts.TextToSpeech.SUCCESS) {
                        ttsReady = true
                        try {
                            tts?.language = java.util.Locale.SIMPLIFIED_CHINESE
                        } catch (e: Exception) {
                            // keep the engine default language
                        }
                        pendingSpeak?.let { doSpeak(it) }
                        pendingSpeak = null
                    } else {
                        // Init failed (v0.6.128): release the dead
                        // engine instead of leaving it in the
                        // field. A non-null tts with ttsReady
                        // stuck false made every later request
                        // just overwrite pendingSpeak and never
                        // retry, so one transient failure muted
                        // readout for the whole process. Clearing
                        // the field lets the next request build a
                        // fresh engine.
                        try {
                            tts?.shutdown()
                        } catch (e: Exception) {
                            // already gone
                        }
                        tts = null
                        pendingSpeak = null
                    }
                }
            } else if (!ttsReady) {
                pendingSpeak = text
            } else {
                doSpeak(text)
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun doSpeak(text: String) {
        try {
            tts?.speak(
                text,
                android.speech.tts.TextToSpeech.QUEUE_FLUSH,
                null,
                "tuxunassist-speak"
            )
        } catch (e: Exception) {
            // engine went away; nothing sensible to report per-call
        }
    }

    private fun usageAccessGranted(): Boolean {
        return try {
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as android.app.AppOpsManager
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
                    android.os.Process.myUid(), packageName
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
                    android.os.Process.myUid(), packageName
                )
            }
            mode == android.app.AppOpsManager.MODE_ALLOWED
        } catch (e: Exception) {
            false
        }
    }

    /** Most recent foreground package via UsageStats events, or null. */
    private fun foregroundPackage(): String? {
        if (!usageAccessGranted()) return null
        return try {
            val usm = getSystemService(Context.USAGE_STATS_SERVICE) as android.app.usage.UsageStatsManager
            val now = System.currentTimeMillis()
            val events = usm.queryEvents(now - 60_000, now)
            val event = android.app.usage.UsageEvents.Event()
            var last: String? = null
            while (events.hasNextEvent()) {
                events.getNextEvent(event)
                if (event.eventType == android.app.usage.UsageEvents.Event.ACTIVITY_RESUMED ||
                    event.eventType == android.app.usage.UsageEvents.Event.MOVE_TO_FOREGROUND
                ) {
                    last = event.packageName
                }
            }
            last
        } catch (e: Exception) {
            null
        }
    }

    /** Owner-only restricted-app notification (v0.6.206):
     *  posted on its own channel when the peer opens an app
     *  on the owner's invisible-apps list. It lives only on
     *  this phone; the peer is never told it fired. Best
     *  effort — without the notification permission the
     *  platform drops it and the in-app popup plus the
     *  session-history count remain the record. */
    private fun postOwnerNotification(title: String, body: String) {
        try {
            val channelId = "owner_alerts"
            val manager =
                getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.createNotificationChannel(
                    NotificationChannel(
                        channelId, "名单提醒",
                        NotificationManager.IMPORTANCE_DEFAULT
                    )
                )
            }
            val open = PendingIntent.getActivity(
                this, 3,
                Intent(this, MainActivity::class.java),
                PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE
            )
            val notification = NotificationCompat.Builder(this, channelId)
                .setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(android.R.drawable.presence_video_online)
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            manager.notify(2, notification)
        } catch (e: Exception) {
            // Best effort only (see above).
        }
    }

    /** Whether a strong biometric can authenticate
     *  (v0.6.207): BiometricManager exists from API 29
     *  (its authenticators form from API 30; API 29 uses
     *  the no-arg form). Below 29, or with nothing
     *  enrolled, the lock is PIN-only. */
    private fun biometricAvailable(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        return try {
            val manager = getSystemService(BiometricManager::class.java)
                ?: return false
            val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                manager.canAuthenticate(
                    BiometricManager.Authenticators.BIOMETRIC_STRONG
                )
            } else {
                @Suppress("DEPRECATION")
                manager.canAuthenticate()
            }
            status == BiometricManager.BIOMETRIC_SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    /** One in-flight biometric prompt's channel result. */
    private var biometricResult: MethodChannel.Result? = null

    /** Runs the system biometric prompt (v0.6.207) and
     *  answers the channel exactly once with 'ok', 'cancel'
     *  or 'unavailable'. A second call while one is in
     *  flight answers 'cancel' immediately. The prompt
     *  offers no system-credential alternative: the app
     *  PIN is the fallback, inside the app. */
    private fun authenticateBiometric(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q ||
            !biometricAvailable()
        ) {
            result.success("unavailable")
            return
        }
        if (biometricResult != null) {
            result.success("cancel")
            return
        }
        biometricResult = result
        val executor =
            androidx.core.content.ContextCompat.getMainExecutor(this)
        // Framework Builder shapes (NOT the AndroidX ones):
        // the negative button takes an executor + listener,
        // and setAllowedAuthenticators exists only from
        // API 30 — on API 29 the prompt runs with its
        // default biometric strength.
        val builder = BiometricPrompt.Builder(this)
            .setTitle("解锁 TuxunAssist")
            .setNegativeButton("取消", executor) { _, _ ->
                answerBiometricOnce("cancel")
            }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_STRONG
            )
        }
        builder.build().authenticate(
            CancellationSignal(),
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(
                    r: BiometricPrompt.AuthenticationResult
                ) = answerBiometricOnce("ok")

                override fun onAuthenticationError(
                    errorCode: Int,
                    errString: CharSequence
                ) {
                    // Framework error codes: the constants
                    // are not exposed on the public
                    // framework class, so the documented
                    // values are used — 10 user cancelled,
                    // 13 negative button.
                    val out = when (errorCode) {
                        10, 13 -> "cancel"
                        else -> "unavailable"
                    }
                    answerBiometricOnce(out)
                }
                // onAuthenticationFailed is not terminal:
                // the prompt stays up for another try.
            }
        )
    }

    /** Answers the in-flight biometric channel result
     *  exactly once (v0.6.207): one dismissal can reach
     *  both the negative-button listener and the error
     *  callback, so every exit funnels through here. */
    private fun answerBiometricOnce(out: String) {
        val pending = biometricResult ?: return
        biometricResult = null
        pending.success(out)
    }

    /** Save an in-session received file into the app-specific
     *  received/ folder. The file name is reduced to its basename on
     *  this side too, and the 4 MiB transfer cap is re-checked. */
    private fun saveReceivedFile(name: String, data: String): String? {
        return try {
            val bytes = android.util.Base64.decode(
                data, android.util.Base64.NO_WRAP
            )
            if (bytes.isEmpty() || bytes.size > 4 * 1024 * 1024) {
                null
            } else {
                val dir = java.io.File(getExternalFilesDir(null), "received")
                    .apply { mkdirs() }
                val safe = java.io.File(name).name.ifBlank { "file" }
                val out = java.io.File(dir, safe)
                out.writeBytes(bytes)
                out.absolutePath
            }
        } catch (e: Exception) {
            null
        }
    }

    /** Share a received file through the system share sheet. Only
     *  files inside the app-specific received/ folder are shared;
     *  FileProvider hands out a temporary read-only URI. */
    private fun shareFile(path: String): Boolean {
        return try {
            val dir = java.io.File(getExternalFilesDir(null), "received")
            val file = java.io.File(path)
            val inside = file.canonicalPath.startsWith(
                dir.canonicalPath + java.io.File.separator
            )
            if (!file.isFile || !inside) {
                false
            } else {
                val uri = androidx.core.content.FileProvider.getUriForFile(
                    this, "$packageName.fileprovider", file
                )
                val type = android.webkit.MimeTypeMap.getSingleton()
                    .getMimeTypeFromExtension(file.extension.lowercase())
                    ?: "*/*"
                val send = Intent(Intent.ACTION_SEND).apply {
                    this.type = type
                    putExtra(Intent.EXTRA_STREAM, uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                startActivity(Intent.createChooser(send, null))
                true
            }
        } catch (e: Exception) {
            false
        }
    }

    private fun deviceName(): String {
        val name = try {
            Settings.Global.getString(contentResolver, Settings.Global.DEVICE_NAME)
        } catch (e: Exception) {
            null
        }
        return if (name.isNullOrBlank()) Build.MODEL ?: "Android" else name
    }

    private fun localIp(): String? {
        try {
            val ifaces = NetworkInterface.getNetworkInterfaces() ?: return null
            for (iface in ifaces) {
                if (!iface.isUp || iface.isLoopback) continue
                for (addr in iface.inetAddresses) {
                    val host = addr.hostAddress ?: continue
                    if (!addr.isLoopbackAddress && host.indexOf(':') < 0 &&
                        addr.isSiteLocalAddress
                    ) {
                        return host
                    }
                }
            }
        } catch (e: Exception) {
            // fall through
        }
        return null
    }

    // Wi-Fi reconnect recovery: NSD registrations/discoveries often die
    // silently when Wi-Fi drops and reconnects. When a Wi-Fi network
    // becomes available again, restart whichever of hosting/discovery is
    // active and re-acquire the multicast lock (debounced 1 s).
    private var netCallback: android.net.ConnectivityManager.NetworkCallback? = null
    private val netRestart = Runnable {
        if (!nsdHosting && !nsdDiscovering) return@Runnable
        try {
            if (multicastLock?.isHeld == true) multicastLock?.release()
        } catch (e: Exception) {
            // ignore
        }
        multicastLock = null
        if (nsdHosting) startNsdHost(lastHostCustomName)
        if (nsdDiscovering) startDiscovery()
    }

    // Shizuku listeners (v0.6.128): named fields, not anonymous
    // lambdas. Shizuku keeps its listeners in process-global
    // static lists, so a listener registered without a kept
    // reference can never be removed: every activity recreation
    // stacked another permanent set capturing a dead activity,
    // and on binder events all sets fired at once, each racing
    // the live instance's binding work. onDestroy removes these
    // exact instances (remove counterparts verified against the
    // published 13.1.5 api artifact).
    private val shizukuPermissionListener =
        Shizuku.OnRequestPermissionResultListener { _, grantResult ->
            if (grantResult ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
            ) {
                ensureShizukuInputBound()
            }
        }

    private val shizukuBinderReceivedListener =
        Shizuku.OnBinderReceivedListener {
            // Official lifecycle pattern (v0.6.9): track the
            // binder itself. The sticky registration fires at
            // once if it is already here, and again if Shizuku
            // starts after us.
            try {
                if (Shizuku.checkSelfPermission() ==
                    android.content.pm.PackageManager.PERMISSION_GRANTED
                ) {
                    ensureShizukuInputBound()
                }
            } catch (e: Exception) {
                // Binder raced us; the status call reports truth.
            }
        }

    private val shizukuBinderDeadListener =
        Shizuku.OnBinderDeadListener {
            // On death, drop the input proxy instead of calling
            // into a dead binder.
            shizukuInput = null
        }

    private fun registerNetworkCallback() {
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE)
                as android.net.ConnectivityManager
            val request = android.net.NetworkRequest.Builder()
                .addTransportType(android.net.NetworkCapabilities.TRANSPORT_WIFI)
                .build()
            val callback = object :
                android.net.ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: android.net.Network) {
                    nsdHandler.removeCallbacks(netRestart)
                    nsdHandler.postDelayed(netRestart, 1000)
                }
            }
            netCallback = callback
            cm.registerNetworkCallback(request, callback, nsdHandler)
        } catch (e: Exception) {
            // Best effort: the failure-retry path still applies.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        nsdManager = getSystemService(Context.NSD_SERVICE) as NsdManager
        registerNetworkCallback()
        requestNearbyPermissions()
        try {
            // The binder reaches this process through the
            // ShizukuProvider declared in the manifest.
            Shizuku.addRequestPermissionResultListener(
                shizukuPermissionListener
            )
            Shizuku.addBinderReceivedListenerSticky(
                shizukuBinderReceivedListener
            )
            Shizuku.addBinderDeadListener(shizukuBinderDeadListener)
        } catch (e: Exception) {
            // Shizuku absent: enhancement stays off, app works as before.
        }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, nsdChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    nsdSink = events
                }

                override fun onCancel(arguments: Any?) {
                    nsdSink = null
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestCapture" -> {
                        if (pendingResult != null) {
                            result.error("busy", "capture request already in progress", null)
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        val mpm = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                        @Suppress("DEPRECATION")
                        try {
                            startActivityForResult(mpm.createScreenCaptureIntent(), reqCapture)
                        } catch (e: Exception) {
                            // The system consent prompt could not be
                            // shown: free the slot and report a plain
                            // failure, instead of leaving every later
                            // request stuck on "busy" for the rest of
                            // this activity's life (v0.6.125).
                            pendingResult = null
                            result.success(false)
                        }
                    }
                    "stopCapture" -> {
                        stopService(Intent(this, CaptureService::class.java))
                        result.success(true)
                    }
                    "captureStatus" -> result.success(
                        mapOf(
                            "running" to CaptureService.running,
                            "frames" to CaptureService.frameCount,
                            "stopReason" to CaptureService.stopReason,
                            "stopMenuPending" to CaptureService.stopMenuPending
                        )
                    )
                    "captureFrame" -> result.success(CaptureService.latestFrameInfo())
                    // Stop-menu bridge (v0.6.205): the floating
                    // bar's tap froze input natively and flagged
                    // a menu request; Dart takes it exactly once.
                    "takeStopMenuRequest" -> {
                        val pending = CaptureService.stopMenuPending
                        CaptureService.stopMenuPending = false
                        result.success(pending)
                    }
                    "setOverlayInputFrozen" -> {
                        CaptureService.inputFrozen =
                            call.argument<Boolean>("frozen") ?: false
                        result.success(true)
                    }
                    "setOverlayPaused" -> {
                        // Only while capture runs: starting the
                        // service for a face change alone would
                        // leave a stray started service behind.
                        if (CaptureService.running) {
                            startService(
                                Intent(this, CaptureService::class.java).apply {
                                    action = CaptureService.ACTION_OVERLAY_FACE
                                    putExtra(
                                        CaptureService.EXTRA_OVERLAY_PAUSED,
                                        call.argument<Boolean>("paused") ?: false
                                    )
                                }
                            )
                        }
                        result.success(true)
                    }
                    "accessibilityEnabled" -> result.success(AssistAccessibilityService.instance != null)
                    "openAccessibilitySettings" -> {
                        openSettingsPage(
                            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                        )
                        result.success(true)
                    }
                    "testTap" -> {
                        val svc = AssistAccessibilityService.instance
                        result.success(svc?.dispatchTestTap() ?: false)
                    }
                    "shizukuStatus" -> result.success(shizukuStatusCode())
                    "requestShizukuPermission" -> {
                        result.success(shizukuRequestPermission())
                    }
                    "openShizukuApp" -> result.success(openShizukuApp())
                    // Injection tiers (v0.6.4): Root > Shizuku >
                    // accessibility, each falling back to the next.
                    // Runs on rootExecutor because a root attempt can
                    // block; the reply is posted to the main thread
                    // exactly once. Order is preserved (single
                    // thread), matching the old main-thread order.
                    "dispatchTap" -> {
                        // Native input freeze (v0.6.205): the
                        // floating bar's tap set this synchronously,
                        // before any Dart code ran — while set, no
                        // dispatch tier is even attempted.
                        if (CaptureService.inputFrozen) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        // Coordinates are read WITHOUT a default
                        // (v0.6.133): a missing key must not become
                        // 0, because normalized (0,0) is the top-left
                        // corner - defaulting it would inject a real
                        // tap nobody asked for, the same ruling the
                        // wire side took in v0.6.132. The Dart bridge
                        // always sends both keys (v0.6.114); absence
                        // means a broken caller and is answered with
                        // an honest false, no dispatch. (A wrong TYPE
                        // still throws at the cast, inside the
                        // framework's error envelope - see the
                        // v0.6.133 ledger in INTERACTION.md.)
                        val x = (call.argument<Number>("x"))?.toFloat()
                        val y = (call.argument<Number>("y"))?.toFloat()
                        if (x == null || y == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        rootExecutor.execute {
                            val ok = try {
                                rootTap(x, y) || shizukuTap(x, y) ||
                                    (AssistAccessibilityService.instance
                                        ?.dispatchTap(x, y) ?: false)
                            } catch (e: Exception) {
                                false
                            }
                            mainHandler.post { result.success(ok) }
                        }
                    }
                    "dispatchSwipe" -> {
                        // Native input freeze (v0.6.205): see
                        // dispatchTap.
                        if (CaptureService.inputFrozen) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        // Same coordinate ruling as dispatchTap
                        // (v0.6.133): no 0 default for a missing
                        // endpoint. durationMs keeps its 300 default
                        // by ruling: a duration only sets how fast
                        // the stroke runs, never where it lands, 300
                        // sits inside every tier's 50-2000 clamp
                        // domain, and it is the pre-parameter
                        // behaviour.
                        val x1 = (call.argument<Number>("x1"))?.toFloat()
                        val y1 = (call.argument<Number>("y1"))?.toFloat()
                        val x2 = (call.argument<Number>("x2"))?.toFloat()
                        val y2 = (call.argument<Number>("y2"))?.toFloat()
                        val dur = (call.argument<Number>("durationMs"))?.toLong() ?: 300L
                        if (x1 == null || y1 == null || x2 == null || y2 == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        rootExecutor.execute {
                            val ok = try {
                                rootSwipe(x1, y1, x2, y2, dur) ||
                                    shizukuSwipe(x1, y1, x2, y2, dur) ||
                                    (AssistAccessibilityService.instance
                                        ?.dispatchSwipe(x1, y1, x2, y2, dur)
                                        ?: false)
                            } catch (e: Exception) {
                                false
                            }
                            mainHandler.post { result.success(ok) }
                        }
                    }
                    "dispatchKey" -> {
                        // Native input freeze (v0.6.205): see
                        // dispatchTap.
                        if (CaptureService.inputFrozen) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val key = call.argument<String>("key") ?: ""
                        rootExecutor.execute {
                            val ok = try {
                                rootKey(key) || shizukuKey(key) ||
                                    (AssistAccessibilityService.instance
                                        ?.dispatchKey(key) ?: false)
                            } catch (e: Exception) {
                                false
                            }
                            mainHandler.post { result.success(ok) }
                        }
                    }
                    "rootStatus" -> result.success(rootStatusCode())
                    "requestRootAccess" -> {
                        // The ONLY place su is executed for a status
                        // check, and only because the user tapped the
                        // button: the root manager prompt decides.
                        rootExecutor.execute {
                            val (ok, out) = runSu("id", 20000)
                            val granted = ok && out.contains("uid=0")
                            if (granted) rootGranted = true
                            mainHandler.post { result.success(granted) }
                        }
                    }
                    "rootGrantSpecial" -> {
                        // Fixed whitelist commands, this app only.
                        val which = call.argument<String>("which") ?: ""
                        rootExecutor.execute {
                            val cmd = when (which) {
                                "overlay" ->
                                    "appops set $packageName SYSTEM_ALERT_WINDOW allow"
                                "usage" ->
                                    "appops set $packageName GET_USAGE_STATS allow"
                                "battery" ->
                                    "dumpsys deviceidle whitelist +$packageName"
                                else -> null
                            }
                            val ok = cmd != null && rootGranted &&
                                runSu(cmd, 6000).first
                            mainHandler.post { result.success(ok) }
                        }
                    }
                    "startShizukuViaRoot" -> {
                        rootExecutor.execute {
                            var alive = false
                            if (rootGranted) {
                                val script =
                                    "/data/data/moe.shizuku.privileged.api/start.sh"
                                val hasScript = runSu(
                                    "test -f $script", 4000
                                ).first
                                if (hasScript) {
                                    runSu("sh $script", 8000)
                                } else {
                                    val libDir = try {
                                        packageManager.getApplicationInfo(
                                            "moe.shizuku.privileged.api", 0
                                        ).nativeLibraryDir
                                    } catch (e: Exception) {
                                        null
                                    }
                                    if (libDir != null) {
                                        runSu(
                                            "cp $libDir/libshizuku.so " +
                                                "/data/local/tmp/tuxunassist_shizuku_starter " +
                                                "&& chmod 755 /data/local/tmp/tuxunassist_shizuku_starter " +
                                                "&& /data/local/tmp/tuxunassist_shizuku_starter",
                                            8000
                                        )
                                    }
                                }
                                // Success = the service actually
                                // answers, not the command's exit code.
                                for (i in 0 until 10) {
                                    val ping = try {
                                        Shizuku.pingBinder()
                                    } catch (e: Exception) {
                                        false
                                    }
                                    if (ping) {
                                        alive = true
                                        break
                                    }
                                    Thread.sleep(500)
                                }
                            }
                            mainHandler.post { result.success(alive) }
                        }
                    }
                    "setStreamWidth" -> {
                        val w = (call.argument<Number>("width"))?.toInt() ?: 540
                        CaptureService.targetWidth = w
                        result.success(true)
                    }
                    "setKeepScreenOn" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        if (on) {
                            window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                        result.success(true)
                    }
                    "overlayGranted" -> result.success(
                        android.provider.Settings.canDrawOverlays(this)
                    )
                    "openOverlaySettings" -> {
                        openSettingsPage(
                            Intent(
                                android.provider.Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                android.net.Uri.parse("package:$packageName")
                            )
                        )
                        result.success(true)
                    }
                    "batteryOptIgnored" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as android.os.PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "openBatterySettings" -> {
                        // Straight to this app's own battery-optimization
                        // prompt (v0.6.3); some ROMs refuse it, so fall
                        // back to the optimization list page.
                        try {
                            startActivity(
                                Intent(
                                    android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    android.net.Uri.parse("package:$packageName")
                                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                        } catch (e: Exception) {
                            startActivity(
                                Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            )
                        }
                        result.success(true)
                    }
                    "notificationsEnabled" -> result.success(
                        androidx.core.app.NotificationManagerCompat
                            .from(this).areNotificationsEnabled()
                    )
                    "openNotificationSettings" -> {
                        openSettingsPage(
                            Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(
                                    android.provider.Settings.EXTRA_APP_PACKAGE,
                                    packageName
                                )
                        )
                        result.success(true)
                    }
                    "nearbyGranted" -> result.success(nearbyGranted())
                    "cameraGranted" -> result.success(
                        checkSelfPermission(android.Manifest.permission.CAMERA) ==
                            android.content.pm.PackageManager.PERMISSION_GRANTED
                    )
                    "openAppSettings" -> {
                        openSettingsPage(
                            Intent(
                                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:$packageName")
                            )
                        )
                        result.success(true)
                    }
                    "usageAccessGranted" -> result.success(usageAccessGranted())
                    "openUsageSettings" -> {
                        openSettingsPage(
                            Intent(android.provider.Settings.ACTION_USAGE_ACCESS_SETTINGS)
                        )
                        result.success(true)
                    }
                    "foregroundPackage" -> result.success(foregroundPackage())
                    "saveReceivedFile" -> {
                        val name = call.argument<String>("name") ?: "file"
                        val data = call.argument<String>("data") ?: ""
                        result.success(saveReceivedFile(name, data))
                    }
                    "speakText" -> {
                        val text = call.argument<String>("text") ?: ""
                        result.success(speakText(text))
                    }
                    "shareFile" -> {
                        val path = call.argument<String>("path") ?: ""
                        result.success(shareFile(path))
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(send, null))
                        result.success(true)
                    }
                    "deviceName" -> result.success(deviceName())
                    "localIp" -> result.success(localIp())
                    // Invisible-apps picker data (v0.6.206):
                    // launchable apps via the MAIN/LAUNCHER
                    // intent — the manifest <queries> entry is
                    // the only visibility this gets; there is
                    // deliberately no QUERY_ALL_PACKAGES.
                    "installedApps" -> {
                        val launcher = Intent(Intent.ACTION_MAIN).apply {
                            addCategory(Intent.CATEGORY_LAUNCHER)
                        }
                        val apps = try {
                            packageManager
                                .queryIntentActivities(launcher, 0)
                                .mapNotNull { ri ->
                                    val pkg = ri.activityInfo.packageName
                                    if (pkg == packageName) {
                                        null
                                    } else {
                                        mapOf(
                                            "package" to pkg,
                                            "label" to ri.loadLabel(packageManager).toString()
                                        )
                                    }
                                }
                                .distinctBy { it["package"] }
                                .sortedBy { it["label"] }
                        } catch (e: Exception) {
                            emptyList()
                        }
                        result.success(apps)
                    }
                    // App icons for the invisible-apps picker
                    // (v0.6.313): one batch call, package ->
                    // 144px PNG bytes. Per-package failure
                    // (gone since listing, system refuses)
                    // skips that package only — Dart shows
                    // its placeholder. Same MAIN/LAUNCHER
                    // visibility as installedApps; no
                    // QUERY_ALL_PACKAGES anywhere.
                    "appIcons" -> {
                        val pkgs =
                            call.argument<List<String>>("packages")
                                ?: emptyList()
                        val out = mutableMapOf<String, ByteArray>()
                        for (pkg in pkgs) {
                            try {
                                val drawable =
                                    packageManager.getApplicationIcon(pkg)
                                val size = 144
                                val bitmap = Bitmap.createBitmap(
                                    size, size, Bitmap.Config.ARGB_8888
                                )
                                val canvas = Canvas(bitmap)
                                drawable.setBounds(0, 0, size, size)
                                drawable.draw(canvas)
                                val stream = ByteArrayOutputStream()
                                bitmap.compress(
                                    Bitmap.CompressFormat.PNG, 100, stream
                                )
                                out[pkg] = stream.toByteArray()
                            } catch (e: Exception) {
                                // Skip: placeholder on the Dart side.
                            }
                        }
                        result.success(out)
                    }
                    "postOwnerNotification" -> {
                        postOwnerNotification(
                            call.argument<String>("title") ?: "",
                            call.argument<String>("body") ?: ""
                        )
                        result.success(true)
                    }
                    // App lock biometrics (v0.6.207): the
                    // framework prompt (API 28+); below that,
                    // and with nothing enrolled, the lock
                    // honestly reports unavailable and the
                    // app PIN is the only way in.
                    "biometricAvailable" -> {
                        result.success(biometricAvailable())
                    }
                    "authenticateBiometric" -> {
                        authenticateBiometric(result)
                    }
                    "takePendingJoinLink" -> {
                        val link = pendingJoinLink
                        pendingJoinLink = null
                        result.success(link)
                    }
                    "screenSize" -> {
                        val m = resources.displayMetrics
                        result.success(
                            mapOf("width" to m.widthPixels, "height" to m.heightPixels)
                        )
                    }
                    "nsdStatus" -> result.success(nsdStatusMap())
                    "startNsdHost" -> {
                        startNsdHost(call.argument<String>("name"))
                        result.success(true)
                    }
                    "stopNsdHost" -> {
                        stopNsdHost()
                        result.success(true)
                    }
                    "startDiscovery" -> {
                        startDiscovery()
                        result.success(true)
                    }
                    "stopDiscovery" -> {
                        stopDiscovery()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // ---- Shizuku optional enhancement ----------------------------------
    // Default off. Only the device owner can authorize this app inside
    // Shizuku; when authorized, taps/swipes are injected through a
    // Shizuku user service (IInputManager as shell) and the
    // accessibility path stays as the automatic fallback.
    // ---- Root tier (v0.6.4) ----
    // rootGranted is set ONLY after a user-tapped `su -c id` check
    // returns uid=0 in this process. Passive status checks never
    // execute su (no surprise root-manager prompts). All su work
    // runs on rootExecutor; MethodChannel replies are posted back
    // to the main thread.
    @Volatile private var rootGranted = false
    private val rootExecutor =
        java.util.concurrent.Executors.newSingleThreadExecutor()
    private val mainHandler =
        android.os.Handler(android.os.Looper.getMainLooper())

    private fun suAvailable(): Boolean {
        val paths = arrayOf(
            "/system/bin/su", "/system/xbin/su", "/sbin/su",
            "/system/sbin/su", "/vendor/bin/su", "/su/bin/su",
            "/data/adb/magisk/su"
        )
        return paths.any { java.io.File(it).exists() }
    }

    /** Passive three-state root status; never executes su. */
    private fun rootStatusCode(): String {
        if (rootGranted) return "authorized"
        if (!suAvailable()) return "notRooted"
        return "notAuthorized"
    }

    /** Runs one fixed root command; returns (exitOk, stdout). The
     *  command string is always built from hardcoded templates in
     *  this file — never from peer/session input. */
    private fun runSu(cmd: String, timeoutMs: Long): Pair<Boolean, String> {
        return try {
            val p = ProcessBuilder("su", "-c", cmd)
                .redirectErrorStream(true)
                .start()
            val done = p.waitFor(timeoutMs, java.util.concurrent.TimeUnit.MILLISECONDS)
            if (!done) {
                p.destroy()
                return Pair(false, "")
            }
            val out = p.inputStream.bufferedReader().readText()
            Pair(p.exitValue() == 0, out)
        } catch (e: Exception) {
            Pair(false, "")
        }
    }

    private fun rootCommand(cmd: String): Boolean {
        if (!rootGranted) return false
        return runSu(cmd, 4000).first
    }

    private fun rootTap(x: Float, y: Float): Boolean =
        rootCommand("input tap ${x.toInt()} ${y.toInt()}")

    private fun rootSwipe(
        x1: Float, y1: Float, x2: Float, y2: Float, dur: Long
    ): Boolean = rootCommand(
        "input swipe ${x1.toInt()} ${y1.toInt()} ${x2.toInt()} " +
            "${y2.toInt()} ${dur.coerceIn(50L, 2000L)}"
    )

    private fun rootKey(key: String): Boolean {
        val code = when (key) {
            "back" -> 4
            "home" -> 3
            "recents" -> 187
            else -> return false
        }
        return rootCommand("input keyevent $code")
    }

    // @Volatile (v0.6.121): written from binder/callback threads
    // (ServiceConnection, binder-dead listener), read on the
    // dispatch executor and the main thread — same publication
    // convention as rootGranted above.
    @Volatile private var shizukuInput: ShizukuInputProxy? = null
    private val shizukuConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) {
            shizukuInput = service?.let { ShizukuInputProxy(it) }
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            shizukuInput = null
        }
    }

    private fun shizukuInstalled(): Boolean {
        return try {
            packageManager.getPackageInfo("moe.shizuku.privileged.api", 0)
            true
        } catch (e: Exception) {
            false
        }
    }

    /** Opens a system settings page for one permission row
     *  (v0.6.119): if the exact page does not exist on this
     *  ROM, fall back to this app's details page, then to the
     *  settings home — the same specific-to-general shape as
     *  the battery row's fallback. Never throws: a row tap
     *  must land somewhere deliberate instead of dying
     *  silently on an OEM ROM that lacks the exact page. */
    private fun openSettingsPage(primary: Intent) {
        val attempts = listOf(
            primary,
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                android.net.Uri.parse("package:$packageName")
            ),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in attempts) {
            try {
                startActivity(
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                return
            } catch (e: Exception) {
                // This ROM lacks that page; try the next,
                // more general one.
            }
        }
    }

    /** Opens the Shizuku app's main screen (v0.6.11) so the user
     *  can start the service themselves. False when there is no
     *  launchable entry (not installed / no launcher activity);
     *  the UI says so honestly instead of pretending it opened. */
    private fun openShizukuApp(): Boolean {
        return try {
            val intent = packageManager
                .getLaunchIntentForPackage("moe.shizuku.privileged.api")
                ?: return false
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun shizukuStatusCode(): String {
        if (!shizukuInstalled()) return "notInstalled"
        val alive = try {
            Shizuku.pingBinder()
        } catch (e: Exception) {
            false
        }
        if (!alive) return "notRunning"
        val granted = try {
            Shizuku.checkSelfPermission() ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
        } catch (e: Exception) {
            false
        }
        if (!granted) return "notAuthorized"
        ensureShizukuInputBound()
        return "authorized"
    }

    /** Permission request following the official checkPermission
     *  flow (v0.6.9). Returns a result code so the UI can say what
     *  actually happened instead of silently doing nothing:
     *  granted / requested (dialog shown) / denied (refused before,
     *  the official flow will not show the dialog again — grant it
     *  inside Shizuku) / notRunning / notInstalled / unsupported
     *  (pre-v11 server) / unavailable. */
    private fun shizukuRequestPermission(): String {
        if (!shizukuInstalled()) return "notInstalled"
        val alive = try {
            Shizuku.pingBinder()
        } catch (e: Exception) {
            false
        }
        if (!alive) return "notRunning"
        return try {
            when {
                Shizuku.isPreV11() -> "unsupported"
                Shizuku.checkSelfPermission() ==
                    android.content.pm.PackageManager.PERMISSION_GRANTED ->
                    "granted"
                Shizuku.shouldShowRequestPermissionRationale() -> "denied"
                else -> {
                    Shizuku.requestPermission(4712)
                    "requested"
                }
            }
        } catch (e: Exception) {
            "unavailable"
        }
    }

    private fun ensureShizukuInputBound() {
        if (shizukuInput != null) return
        try {
            val args = Shizuku.UserServiceArgs(
                ComponentName(this, ShizukuInputService::class.java)
            )
                .daemon(false)
                .debuggable(false)
                .processNameSuffix("input")
                .version(1)
            Shizuku.bindUserService(args, shizukuConnection)
        } catch (e: Exception) {
            // Binding is best-effort; accessibility fallback covers us.
        }
    }

    private fun shizukuKey(key: String): Boolean {
        val code = when (key) {
            "back" -> android.view.KeyEvent.KEYCODE_BACK
            "home" -> android.view.KeyEvent.KEYCODE_HOME
            "recents" -> android.view.KeyEvent.KEYCODE_APP_SWITCH
            else -> return false
        }
        val svc = shizukuInput ?: return false
        return try {
            svc.key(code)
        } catch (e: Exception) {
            false
        }
    }

    private fun shizukuTap(x: Float, y: Float): Boolean {
        val svc = shizukuInput ?: return false
        return try {
            svc.tap(x, y)
        } catch (e: Exception) {
            false
        }
    }

    private fun shizukuSwipe(
        x1: Float,
        y1: Float,
        x2: Float,
        y2: Float,
        durationMs: Long
    ): Boolean {
        val svc = shizukuInput ?: return false
        return try {
            svc.swipe(x1, y1, x2, y2, durationMs)
        } catch (e: Exception) {
            false
        }
    }

    // ---- NSD (mDNS) hosting + discovery ---------------------------------
    // Many OEM ROMs silently drop mDNS traffic unless the app holds a
    // WifiManager.MulticastLock, so both hosting and discovery acquire it.
    private var multicastLock: WifiManager.MulticastLock? = null
    private var nsdHosting = false
    private var nsdDiscovering = false
    private val nsdHandler = android.os.Handler(android.os.Looper.getMainLooper())
    // NSD listener callbacks are delivered on NsdManager's
    // internal thread, not the main thread, while the state
    // below is read (nsdStatusMap) and reset on the main
    // thread. These fields therefore publish with @Volatile
    // — the same convention as rootGranted and shizukuInput
    // (whole-layer audit, v0.6.165) — and foundNames is a
    // concurrent set: it is mutated inside resolve/lost
    // callbacks while the main thread reads its size and
    // clears it. The attempts counters' ++ is not atomic
    // against a main-thread reset; the worst outcome is one
    // retry step more or fewer, which the 3-attempt cap and
    // the terminal-state logic are insensitive to.
    @Volatile private var hostRetry: Runnable? = null
    @Volatile private var discoveryRetry: Runnable? = null
    @Volatile private var hostAttempts = 0
    @Volatile private var discoveryAttempts = 0
    @Volatile private var hostState = "idle"
    @Volatile private var hostActualName: String? = null
    @Volatile private var hostError = 0
    @Volatile private var discoveryState = "idle"
    @Volatile private var discoveryError = 0
    private val foundNames: MutableSet<String> =
        java.util.concurrent.ConcurrentHashMap.newKeySet()

    /** Nearby-discovery permission state (v0.6.3): NEARBY_WIFI_DEVICES
     *  on API 33+, ACCESS_FINE_LOCATION below that (same split as the
     *  request in requestNearbyPermissions). */
    private fun nearbyGranted(): Boolean {
        return try {
            val perm = when {
                Build.VERSION.SDK_INT >= 33 ->
                    android.Manifest.permission.NEARBY_WIFI_DEVICES
                Build.VERSION.SDK_INT >= 23 ->
                    android.Manifest.permission.ACCESS_FINE_LOCATION
                else -> return true
            }
            checkSelfPermission(perm) ==
                android.content.pm.PackageManager.PERMISSION_GRANTED
        } catch (e: Exception) {
            false
        }
    }

    private fun requestNearbyPermissions() {
        try {
            val needed = when {
                Build.VERSION.SDK_INT >= 33 ->
                    arrayOf(android.Manifest.permission.NEARBY_WIFI_DEVICES)
                Build.VERSION.SDK_INT >= 23 ->
                    arrayOf(android.Manifest.permission.ACCESS_FINE_LOCATION)
                else -> return
            }
            if (checkSelfPermission(needed[0]) !=
                android.content.pm.PackageManager.PERMISSION_GRANTED
            ) {
                requestPermissions(needed, 4711)
            }
        } catch (e: Exception) {
            // Permission is best-effort; the multicast lock is the main fix.
        }
    }

    private fun acquireMulticastLock() {
        if (multicastLock?.isHeld == true) return
        try {
            val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
            @Suppress("DEPRECATION")
            multicastLock = wifi.createMulticastLock("tuxunassist-mdns").apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (e: Exception) {
            // best effort
        }
    }

    private fun releaseMulticastLockIfIdle() {
        if (nsdHosting || nsdDiscovering) return
        try {
            if (multicastLock?.isHeld == true) multicastLock?.release()
        } catch (e: Exception) {
            // ignore
        }
        multicastLock = null
    }

    private fun nsdStatusMap(): Map<String, Any?> = mapOf(
        "hostState" to hostState,
        "hostName" to hostActualName,
        "hostError" to hostError,
        "discoveryState" to discoveryState,
        "discoveryError" to discoveryError,
        "foundCount" to foundNames.size
    )

    private fun scheduleRetry(kind: String) {
        val attempts = if (kind == "host") hostAttempts else discoveryAttempts
        if (attempts >= 3) {
            // Retries exhausted: settle into a terminal state so
            // the UI can stop claiming it is still retrying
            // (v0.6.29). A manual restart (startNsdHost /
            // startDiscovery) resets the counters and the state.
            if (kind == "host") hostState = "failedFinal" else discoveryState = "failedFinal"
            return
        }
        val delay = longArrayOf(2000, 5000, 10000)[attempts]
        val runnable = Runnable {
            if (kind == "host") startNsdHost(lastHostCustomName) else startDiscovery()
        }
        if (kind == "host") {
            hostAttempts++
            hostRetry = runnable
        } else {
            discoveryAttempts++
            discoveryRetry = runnable
        }
        nsdHandler.postDelayed(runnable, delay)
    }

    private var lastHostCustomName: String? = null

    private fun startNsdHost(customName: String?) {
        lastHostCustomName = customName
        unregisterQuietly()
        acquireMulticastLock()
        nsdHosting = true
        hostState = "registering"
        val shown = if (customName.isNullOrBlank()) deviceName() else customName
        val info = NsdServiceInfo().apply {
            serviceName = "TuxunAssist-$shown"
            serviceType = SERVICE_TYPE
            port = SESSION_PORT
        }
        val listener = object : NsdManager.RegistrationListener {
            override fun onServiceRegistered(i: NsdServiceInfo?) {
                hostAttempts = 0
                hostState = "registered"
                // The system may rename on conflict; read back the real name.
                hostActualName = i?.serviceName
            }
            override fun onRegistrationFailed(i: NsdServiceInfo?, code: Int) {
                hostState = "failed"
                hostError = code
                scheduleRetry("host")
            }
            override fun onServiceUnregistered(i: NsdServiceInfo?) {}
            override fun onUnregistrationFailed(i: NsdServiceInfo?, code: Int) {}
        }
        registrationListener = listener
        nsdManager?.registerService(info, NsdManager.PROTOCOL_DNS_SD, listener)
    }

    private fun unregisterQuietly() {
        registrationListener?.let {
            try {
                nsdManager?.unregisterService(it)
            } catch (e: Exception) {
                // already unregistered
            }
        }
        registrationListener = null
    }

    private fun stopNsdHost() {
        hostRetry?.let { nsdHandler.removeCallbacks(it) }
        hostRetry = null
        hostAttempts = 0
        unregisterQuietly()
        nsdHosting = false
        hostState = "idle"
        hostActualName = null
        releaseMulticastLockIfIdle()
    }

    private fun startDiscovery() {
        stopDiscoveryInternal()
        acquireMulticastLock()
        nsdDiscovering = true
        discoveryState = "searching"
        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(serviceType: String?) {
                discoveryAttempts = 0
                discoveryState = "searching"
            }
            override fun onDiscoveryStopped(serviceType: String?) {}
            override fun onStartDiscoveryFailed(serviceType: String?, code: Int) {
                discoveryState = "failed"
                discoveryError = code
                scheduleRetry("discovery")
            }
            override fun onStopDiscoveryFailed(serviceType: String?, code: Int) {}

            override fun onServiceFound(serviceInfo: NsdServiceInfo?) {
                if (serviceInfo == null) return
                // NSD resolves must be serialized on older Android versions;
                // the number of nearby devices is small, so resolve inline.
                nsdManager?.resolveService(
                    serviceInfo,
                    object : NsdManager.ResolveListener {
                        override fun onResolveFailed(i: NsdServiceInfo?, code: Int) {}
                        override fun onServiceResolved(i: NsdServiceInfo?) {
                            if (i == null) return
                            val host = i.host?.hostAddress ?: return
                            foundNames.add(i.serviceName ?: host)
                            runOnUiThread {
                                nsdSink?.success(
                                    mapOf(
                                        "type" to "found",
                                        "name" to (i.serviceName ?: "TuxunAssist"),
                                        "host" to host,
                                        "port" to i.port
                                    )
                                )
                            }
                        }
                    }
                )
            }

            override fun onServiceLost(serviceInfo: NsdServiceInfo?) {
                if (serviceInfo == null) return
                foundNames.remove(serviceInfo.serviceName ?: "")
                runOnUiThread {
                    nsdSink?.success(
                        mapOf(
                            "type" to "lost",
                            "name" to (serviceInfo.serviceName ?: "")
                        )
                    )
                }
            }
        }
        discoveryListener = listener
        nsdManager?.discoverServices(SERVICE_TYPE, NsdManager.PROTOCOL_DNS_SD, listener)
    }

    private fun stopDiscoveryInternal() {
        discoveryListener?.let {
            try {
                nsdManager?.stopServiceDiscovery(it)
            } catch (e: Exception) {
                // already stopped
            }
        }
        discoveryListener = null
    }

    private fun stopDiscovery() {
        discoveryRetry?.let { nsdHandler.removeCallbacks(it) }
        discoveryRetry = null
        discoveryAttempts = 0
        stopDiscoveryInternal()
        nsdDiscovering = false
        discoveryState = "idle"
        foundNames.clear()
        releaseMulticastLockIfIdle()
    }

    override fun onDestroy() {
        stopNsdHost()
        stopDiscovery()
        // Registration teardown (v0.6.128): everything
        // configureFlutterEngine registered process- or
        // system-wide is removed here, so a recreated activity
        // starts from an empty ledger instead of stacking a
        // second set on top of this instance's registrations.
        try {
            netCallback?.let { cb ->
                val cm = getSystemService(Context.CONNECTIVITY_SERVICE)
                    as android.net.ConnectivityManager
                cm.unregisterNetworkCallback(cb)
            }
        } catch (e: Exception) {
            // not registered (best-effort registration failed)
        }
        netCallback = null
        nsdHandler.removeCallbacks(netRestart)
        try {
            Shizuku.removeRequestPermissionResultListener(
                shizukuPermissionListener
            )
        } catch (e: Exception) {
            // Shizuku absent: nothing was registered either.
        }
        try {
            Shizuku.removeBinderReceivedListener(
                shizukuBinderReceivedListener
            )
        } catch (e: Exception) {
            // Shizuku absent: nothing was registered either.
        }
        try {
            Shizuku.removeBinderDeadListener(shizukuBinderDeadListener)
        } catch (e: Exception) {
            // Shizuku absent: nothing was registered either.
        }
        try {
            rootExecutor.shutdown()
        } catch (e: Exception) {
            // already shut down
        }
        try {
            tts?.shutdown()
        } catch (e: Exception) {
            // already gone
        }
        tts = null
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqCapture) {
            val res = pendingResult
            pendingResult = null
            // A result with no waiter (res == null) means the
            // requesting activity instance is gone — recreated while
            // the system consent prompt was up (e.g. don't-keep-
            // activities). A grant nobody is waiting for starts
            // nothing: the native mirror of the Dart-side rule that
            // a late grant must not leave an orphan capture running
            // (v0.6.68, v0.6.125).
            if (resultCode == Activity.RESULT_OK && data != null && res != null) {
                val svc = Intent(this, CaptureService::class.java).apply {
                    putExtra(CaptureService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(CaptureService.EXTRA_DATA, data)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    startForegroundService(svc)
                } else {
                    startService(svc)
                }
                res.success(true)
            } else {
                res?.success(false)
            }
        }
    }
}
