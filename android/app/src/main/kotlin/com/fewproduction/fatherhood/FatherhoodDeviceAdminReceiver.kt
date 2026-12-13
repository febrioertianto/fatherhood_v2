package com.fewproduction.fatherhood

import android.app.admin.DeviceAdminReceiver
import android.content.Context
import android.content.Intent
import android.widget.Toast

class FatherhoodDeviceAdminReceiver : DeviceAdminReceiver() {
    override fun onEnabled(context: Context, intent: Intent) {
        super.onEnabled(context, intent)
        Toast.makeText(
            context,
            "Proteksi Anti-Uninstall Fatherhood aktif.",
            Toast.LENGTH_SHORT
        ).show()
    }

    override fun onDisableRequested(context: Context, intent: Intent): CharSequence {
        return "Izin Admin Fatherhood dilindungi oleh Orang Tua. Nonaktifkan dari Dashboard Orang Tua jika ingin menghapus aplikasi."
    }

    override fun onDisabled(context: Context, intent: Intent) {
        super.onDisabled(context, intent)
        Toast.makeText(
            context,
            "Proteksi Admin Fatherhood dinonaktifkan.",
            Toast.LENGTH_SHORT
        ).show()
    }
}
