package com.fewproduction.fatherhood

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo

/**
 * Protects ONLY Fatherhood from being uninstalled or having its Device Admin disabled
 * when anti-uninstall protection is enabled for a child account.
 */
class AntiUninstallAccessibilityService : AccessibilityService() {

    companion object {
        const val PREFS_NAME = "fatherhood_mdm_prefs"
        const val KEY_ANTI_UNINSTALL = "anti_uninstall_enabled"
        private var lastBlockTime = 0L

        fun isProtectionEnabled(context: Context): Boolean {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            return prefs.getBoolean(KEY_ANTI_UNINSTALL, false)
        }

        fun setProtectionEnabled(context: Context, enabled: Boolean) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putBoolean(KEY_ANTI_UNINSTALL, enabled).apply()
        }
    }

    private val protectedSettingsPackages = setOf(
        "com.android.settings",
        "com.google.android.packageinstaller",
        "com.android.packageinstaller",
        "com.miui.packageinstaller",
        "com.samsung.android.packageinstaller",
        "com.coloros.safecenter",
        "com.oplus.appdetail"
    )

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        if (!isProtectionEnabled(this)) return

        val pkg = event.packageName?.toString() ?: return
        if (!protectedSettingsPackages.contains(pkg)) return

        val now = System.currentTimeMillis()
        if (now - lastBlockTime < 800) return

        val root = rootInActiveWindow ?: return
        val shouldBlock = containsSensitiveFatherhoodScreen(root)
        root.recycle()

        if (shouldBlock) {
            lastBlockTime = now
            performGlobalAction(GLOBAL_ACTION_BACK)
            performGlobalAction(GLOBAL_ACTION_HOME)

            val launchIntent = Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            startActivity(launchIntent)
        }
    }

    private fun containsSensitiveFatherhoodScreen(node: AccessibilityNodeInfo?): Boolean {
        if (node == null) return false

        val text = node.text?.toString()?.lowercase() ?: ""
        val desc = node.contentDescription?.toString()?.lowercase() ?: ""
        val combined = "$text $desc"

        val mentionsFatherhood = combined.contains("fatherhood") ||
            combined.contains("com.fewproduction.fatherhood")

        val mentionsAdminOrUninstall = combined.contains("device admin") ||
            combined.contains("admin perangkat") ||
            combined.contains("aplikasi admin") ||
            combined.contains("uninstall") ||
            combined.contains("hapus instalasi") ||
            combined.contains("copot pemasangan") ||
            combined.contains("nonaktifkan") ||
            combined.contains("deactivate")

        if (mentionsFatherhood && mentionsAdminOrUninstall) {
            return true
        }

        // Also block Settings -> App Info for Fatherhood (e.g. Force Stop / Uninstall buttons visible alongside Fatherhood title)
        if (mentionsFatherhood && (combined.contains("force stop") || combined.contains("paksa berhenti"))) {
            return true
        }

        for (i in 0 until node.childCount) {
            val child = node.getChild(i)
            if (child != null) {
                val found = containsSensitiveFatherhoodScreen(child)
                child.recycle()
                if (found) return true
            }
        }
        return false
    }

    override fun onInterrupt() {}
}
