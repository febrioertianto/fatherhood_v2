package com.fewproduction.fatherhood

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONObject

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        if (context == null) return
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == "com.htc.intent.action.QUICKBOOT_POWERON") {

            try {
                val prefs = context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                val currentUserJson = prefs.getString("flutter.current_user", null) ?: return
                val userObj = JSONObject(currentUserJson)
                val role = userObj.optString("role", "")
                val username = userObj.optString("username", "")

                if (role == "anak" && username.isNotEmpty()) {
                    // Check locked state & remaining seconds
                    val isLocked = prefs.getBoolean("flutter.device_locked_$username", false)
                    val keySecs = "flutter.remaining_seconds_$username"
                    val remainingSecs = if (prefs.contains(keySecs)) {
                        try {
                            prefs.getLong(keySecs, 60L * 60).toInt()
                        } catch (_: Exception) {
                            prefs.getInt(keySecs, 60 * 60)
                        }
                    } else {
                        60 * 60
                    }

                    // Start MDM Foreground Service on Boot
                    val serviceIntent = Intent(context, MdmForegroundService::class.java).apply {
                        this.action = MdmForegroundService.ACTION_START
                        putExtra(MdmForegroundService.EXTRA_USERNAME, username)
                        putExtra(MdmForegroundService.EXTRA_SECONDS, if (isLocked) 0 else remainingSecs)
                    }

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        context.startForegroundService(serviceIntent)
                    } else {
                        context.startService(serviceIntent)
                    }

                    // If device was locked when rebooted, launch Quiz / Interceptor immediately!
                    if (isLocked || remainingSecs <= 0) {
                        val activityIntent = Intent(context, MainActivity::class.java).apply {
                            this.action = "TRIGGER_QUIZ"
                            putExtra("ACTION", "TRIGGER_QUIZ")
                            addFlags(
                                Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP
                            )
                        }
                        context.startActivity(activityIntent)
                    }
                }
            } catch (e: Exception) {
                e.printStackTrace()
            }
        }
    }
}
