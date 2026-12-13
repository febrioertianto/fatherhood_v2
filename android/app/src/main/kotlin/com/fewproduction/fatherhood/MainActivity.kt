package com.fewproduction.fatherhood

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        const val CHANNEL = "com.fewproduction.fatherhood/mdm"
        private var methodChannel: MethodChannel? = null
        private var lastNotifyTime = 0L

        fun notifyScreenTimeExpired() {
            if (MdmForegroundService.isQuizActive) return
            val now = System.currentTimeMillis()
            if (now - lastNotifyTime < 3000) return // Debounce 3s to prevent flood
            lastNotifyTime = now
            methodChannel?.invokeMethod("onScreenTimeExpired", null)
        }

        fun openFreeSpaceDialog() {
            methodChannel?.invokeMethod("onOpenFreeSpace", null)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "checkOverlayPermission" -> {
                    val canDraw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        Settings.canDrawOverlays(this)
                    } else {
                        true
                    }
                    result.success(canDraw)
                }
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            val intent = Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                            startActivity(intent)
                            result.success(true)
                        }
                    } else {
                        result.success(true)
                    }
                }
                "startMdmService" -> {
                    val username = call.argument<String>("username") ?: ""
                    val seconds = call.argument<Int>("remainingSeconds") ?: (60 * 60)
                    val intent = Intent(this, MdmForegroundService::class.java).apply {
                        action = MdmForegroundService.ACTION_START
                        putExtra(MdmForegroundService.EXTRA_USERNAME, username)
                        putExtra(MdmForegroundService.EXTRA_SECONDS, seconds)
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }
                "stopMdmService" -> {
                    val intent = Intent(this, MdmForegroundService::class.java).apply {
                        action = MdmForegroundService.ACTION_STOP
                    }
                    startService(intent)
                    result.success(true)
                }
                "updateRemainingSeconds" -> {
                    val seconds = call.argument<Int>("remainingSeconds") ?: 0
                    val intent = Intent(this, MdmForegroundService::class.java).apply {
                        action = MdmForegroundService.ACTION_UPDATE_SECONDS
                        putExtra(MdmForegroundService.EXTRA_SECONDS, seconds)
                    }
                    startService(intent)
                    result.success(true)
                }
                "setQuizActive" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    MdmForegroundService.setQuizActive(active)
                    result.success(true)
                }
                "setScheduledFreeSpace" -> {
                    val active = call.argument<Boolean>("active") ?: false
                    MdmForegroundService.setScheduledFreeSpace(active)
                    result.success(true)
                }
                "lockDeviceNow" -> {
                    MdmForegroundService.lockNow()
                    result.success(true)
                }
                "unlockDevice" -> {
                    val seconds = call.argument<Int>("remainingSeconds") ?: (60 * 60)
                    MdmForegroundService.unlock(seconds)
                    result.success(true)
                }
                "isDeviceLocked" -> {
                    result.success(MdmForegroundService.isDeviceLocked)
                }
                "getRemainingSeconds" -> {
                    result.success(MdmForegroundService.remainingSeconds)
                }
                "bringAppToFront" -> {
                    val intent = Intent(this, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP
                    }
                    startActivity(intent)
                    MdmForegroundService.hideOverlayLock()
                    result.success(true)
                }
                "isDeviceAdminActive" -> {
                    val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
                    val admin = ComponentName(this, FatherhoodDeviceAdminReceiver::class.java)
                    result.success(dpm.isAdminActive(admin))
                }
                "requestDeviceAdmin" -> {
                    val admin = ComponentName(this, FatherhoodDeviceAdminReceiver::class.java)
                    val intent = Intent(DevicePolicyManager.ACTION_ADD_DEVICE_ADMIN).apply {
                        putExtra(DevicePolicyManager.EXTRA_DEVICE_ADMIN, admin)
                        putExtra(
                            DevicePolicyManager.EXTRA_ADD_EXPLANATION,
                            "Aktifkan agar Fatherhood tidak dapat dihapus tanpa izin Orang Tua."
                        )
                    }
                    startActivity(intent)
                    result.success(true)
                }
                "disableDeviceAdmin" -> {
                    val dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
                    val admin = ComponentName(this, FatherhoodDeviceAdminReceiver::class.java)
                    if (dpm.isAdminActive(admin)) {
                        dpm.removeActiveAdmin(admin)
                    }
                    AntiUninstallAccessibilityService.setProtectionEnabled(this, false)
                    result.success(true)
                }
                "isAccessibilityServiceEnabled" -> {
                    result.success(isAccessibilityEnabled(this))
                }
                "requestAccessibilityPermission" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    startActivity(intent)
                    result.success(true)
                }
                "setAntiUninstallEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    AntiUninstallAccessibilityService.setProtectionEnabled(this, enabled)
                    result.success(true)
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private fun isAccessibilityEnabled(context: Context): Boolean {
        val expectedComponent = ComponentName(context, AntiUninstallAccessibilityService::class.java)
        val enabledServices = Settings.Secure.getString(
            context.contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false

        val splitter = TextUtils.SimpleStringSplitter(':')
        splitter.setString(enabledServices)
        while (splitter.hasNext()) {
            val componentName = ComponentName.unflattenFromString(splitter.next())
            if (componentName != null && componentName == expectedComponent) {
                return true
            }
        }
        return false
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        MdmForegroundService.hideOverlayLock()
        handleIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        MdmForegroundService.setAppInForeground(true)
        MdmForegroundService.hideOverlayLock()
        if (MdmForegroundService.isDeviceLocked || MdmForegroundService.isQuizActive) {
            MdmForegroundService.pauseMedia()
        }
        handleIntent(intent)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Prevent child from leaving quiz or locked state via Home/Recents button
        if (MdmForegroundService.isDeviceLocked || MdmForegroundService.isQuizActive) {
            MdmForegroundService.pauseMedia()
            val intent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            try {
                startActivity(intent)
            } catch (_: Exception) {}
        }
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: android.content.res.Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        if (isInPictureInPictureMode) {
            // Fatherhood should NEVER be minimized into PiP mode
            val intent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            try {
                startActivity(intent)
            } catch (_: Exception) {}
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        // Never trigger overlay or activity launch on focus change to prevent infinite blinking loop
        if (hasFocus) {
            MdmForegroundService.setAppInForeground(true)
            MdmForegroundService.hideOverlayLock()
        }
    }

    override fun onPause() {
        super.onPause()
        // Graceful pause - do not trigger startActivity here to avoid thrashing
    }

    override fun onStop() {
        super.onStop()
        MdmForegroundService.setAppInForeground(false)
        // Show overlay over background apps only when Fatherhood is completely stopped / hidden
        if (MdmForegroundService.isDeviceLocked || MdmForegroundService.isQuizActive) {
            MdmForegroundService.showOverlayLock()
        }
    }

    private fun handleIntent(intent: Intent?) {
        val action = intent?.getStringExtra("ACTION") ?: intent?.action
        if (action == "OPEN_FREE_SPACE") {
            setIntent(Intent(this, MainActivity::class.java))
            openFreeSpaceDialog()
        } else if (action == "TRIGGER_QUIZ") {
            setIntent(Intent(this, MainActivity::class.java))
            // Only trigger quiz if the device is genuinely locked or remainingSeconds <= 0!
            // Prevents false quiz triggering when screen turns on and playtime is still active.
            if (MdmForegroundService.isDeviceLocked || MdmForegroundService.remainingSeconds <= 0) {
                MdmForegroundService.pauseMedia()
                notifyScreenTimeExpired()
            }
        }
    }
}
