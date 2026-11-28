package com.tuxunassist.android

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import android.provider.Settings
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

    // NSD (mDNS) state for LAN discovery.
    private var nsdManager: NsdManager? = null
    private var registrationListener: NsdManager.RegistrationListener? = null
    private var discoveryListener: NsdManager.DiscoveryListener? = null
    private var nsdSink: EventChannel.EventSink? = null

    companion object {
        const val SERVICE_TYPE = "_tuxunassist._tcp."
        const val SESSION_PORT = 47810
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        nsdManager = getSystemService(Context.NSD_SERVICE) as NsdManager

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
                        startActivityForResult(mpm.createScreenCaptureIntent(), reqCapture)
                    }
                    "stopCapture" -> {
                        stopService(Intent(this, CaptureService::class.java))
                        result.success(true)
                    }
                    "captureStatus" -> result.success(
                        mapOf(
                            "running" to CaptureService.running,
                            "frames" to CaptureService.frameCount
                        )
                    )
                    "captureFrame" -> result.success(CaptureService.latestFrameInfo())
                    "accessibilityEnabled" -> result.success(AssistAccessibilityService.instance != null)
                    "openAccessibilitySettings" -> {
                        startActivity(
                            Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        )
                        result.success(true)
                    }
                    "testTap" -> {
                        val svc = AssistAccessibilityService.instance
                        result.success(svc?.dispatchTestTap() ?: false)
                    }
                    "dispatchTap" -> {
                        val x = (call.argument<Number>("x"))?.toFloat() ?: 0f
                        val y = (call.argument<Number>("y"))?.toFloat() ?: 0f
                        val svc = AssistAccessibilityService.instance
                        result.success(svc?.dispatchTap(x, y) ?: false)
                    }
                    "dispatchSwipe" -> {
                        val x1 = (call.argument<Number>("x1"))?.toFloat() ?: 0f
                        val y1 = (call.argument<Number>("y1"))?.toFloat() ?: 0f
                        val x2 = (call.argument<Number>("x2"))?.toFloat() ?: 0f
                        val y2 = (call.argument<Number>("y2"))?.toFloat() ?: 0f
                        val dur = (call.argument<Number>("durationMs"))?.toLong() ?: 300L
                        val svc = AssistAccessibilityService.instance
                        result.success(svc?.dispatchSwipe(x1, y1, x2, y2, dur) ?: false)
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
                    "deviceName" -> result.success(deviceName())
                    "localIp" -> result.success(localIp())
                    "screenSize" -> {
                        val m = resources.displayMetrics
                        result.success(
                            mapOf("width" to m.widthPixels, "height" to m.heightPixels)
                        )
                    }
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

    private var nsdHostRetryUsed = false
    private var nsdDiscoveryRetryUsed = false

    private fun startNsdHost(customName: String?) {
        stopNsdHost()
        val shown = if (customName.isNullOrBlank()) deviceName() else customName
        val info = NsdServiceInfo().apply {
            serviceName = "TuxunAssist-$shown"
            serviceType = SERVICE_TYPE
            port = SESSION_PORT
        }
        val listener = object : NsdManager.RegistrationListener {
            override fun onServiceRegistered(i: NsdServiceInfo?) {
                nsdHostRetryUsed = false
            }
            override fun onRegistrationFailed(i: NsdServiceInfo?, code: Int) {
                if (!nsdHostRetryUsed) {
                    nsdHostRetryUsed = true
                    android.os.Handler(android.os.Looper.getMainLooper())
                        .postDelayed({ startNsdHost(customName) }, 2000)
                }
            }
            override fun onServiceUnregistered(i: NsdServiceInfo?) {}
            override fun onUnregistrationFailed(i: NsdServiceInfo?, code: Int) {}
        }
        registrationListener = listener
        nsdManager?.registerService(info, NsdManager.PROTOCOL_DNS_SD, listener)
    }

    private fun stopNsdHost() {
        registrationListener?.let {
            try {
                nsdManager?.unregisterService(it)
            } catch (e: Exception) {
                // already unregistered
            }
        }
        registrationListener = null
    }

    private fun startDiscovery() {
        stopDiscovery()
        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(serviceType: String?) {
                nsdDiscoveryRetryUsed = false
            }
            override fun onDiscoveryStopped(serviceType: String?) {}
            override fun onStartDiscoveryFailed(serviceType: String?, code: Int) {
                if (!nsdDiscoveryRetryUsed) {
                    nsdDiscoveryRetryUsed = true
                    android.os.Handler(android.os.Looper.getMainLooper())
                        .postDelayed({ startDiscovery() }, 2000)
                }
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

    private fun stopDiscovery() {
        discoveryListener?.let {
            try {
                nsdManager?.stopServiceDiscovery(it)
            } catch (e: Exception) {
                // already stopped
            }
        }
        discoveryListener = null
    }

    override fun onDestroy() {
        stopNsdHost()
        stopDiscovery()
        super.onDestroy()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqCapture) {
            val res = pendingResult
            pendingResult = null
            if (resultCode == Activity.RESULT_OK && data != null) {
                val svc = Intent(this, CaptureService::class.java).apply {
                    putExtra(CaptureService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(CaptureService.EXTRA_DATA, data)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    startForegroundService(svc)
                } else {
                    startService(svc)
                }
                res?.success(true)
            } else {
                res?.success(false)
            }
        }
    }
}
