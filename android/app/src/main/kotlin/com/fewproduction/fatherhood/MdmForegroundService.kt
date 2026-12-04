package com.fewproduction.fatherhood

import android.app.*
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.Button
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat

class MdmForegroundService : Service() {

    enum class LockState {
        PLAYING,
        GRACE_PERIOD,
        LOCKED
    }

    companion object {
        const val CHANNEL_ID = "fatherhood_mdm_monitor_channel"
        const val CHANNEL_ALERT_ID = "fatherhood_mdm_alert_channel"
        const val NOTIFICATION_ID = 2024
        const val ALERT_NOTIFICATION_ID = 2025

        const val ACTION_START = "ACTION_START"
        const val ACTION_STOP = "ACTION_STOP"
        const val ACTION_UPDATE_SECONDS = "ACTION_UPDATE_SECONDS"
        const val ACTION_LOCK = "ACTION_LOCK"
        const val ACTION_UNLOCK = "ACTION_UNLOCK"
        const val ACTION_HIDE_OVERLAY = "ACTION_HIDE_OVERLAY"

        const val EXTRA_USERNAME = "EXTRA_USERNAME"
        const val EXTRA_SECONDS = "EXTRA_SECONDS"

        var isServiceRunning = false
            private set
        var isDeviceLocked = false
            private set
        var remainingSeconds = 60 * 60
            private set
        var childUsername = ""
            private set

        var isAppInForeground = false
            private set
        var isQuizActive = false
            private set
        var isScheduledFreeSpace = false
            private set

        private var instance: MdmForegroundService? = null

        fun unlock(newSeconds: Int) {
            instance?.performUnlock(newSeconds)
        }

        fun lockNow() {
            instance?.performLockNow()
        }

        fun hideOverlayLock() {
            instance?.removeOverlayView()
        }

        fun showOverlayLock() {
            instance?.showOverlayView()
        }

        fun setAppInForeground(inForeground: Boolean) {
            isAppInForeground = inForeground
            if (inForeground) {
                instance?.removeOverlayView()
            } else {
                if (isDeviceLocked || isQuizActive) {
                    instance?.showOverlayView()
                }
            }
        }

        fun setQuizActive(active: Boolean) {
            isQuizActive = active
            if (active && isAppInForeground) {
                instance?.removeOverlayView()
            } else if (active && !isAppInForeground) {
                instance?.showOverlayView()
            }
        }

        fun setScheduledFreeSpace(active: Boolean) {
            isScheduledFreeSpace = active
            if (active) {
                instance?.performUnlock(24 * 3600)
            }
        }

        fun pauseMedia() {
            instance?.pauseMediaPlayback()
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var tickerRunnable: Runnable? = null
    private var overlayView: View? = null

    private var lockState = LockState.PLAYING
    private var graceSecondsRemaining = 3

    private var isScreenInteractiveState = true
    private var lastActiveTimestamp: Long = 0L

    // Media and Cloud Sync state
    private var audioFocusRequest: AudioFocusRequest? = null
    private var tickerLoopCount = 0
    private var lastProcessedAdjustmentTs: Long = 0L
    private var lastProcessedApprovalTs: Long = 0L
    private var lastUnlockTimestamp: Long = 0L
    private var isPollingCloud = false

    private val screenReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_SCREEN_ON -> {
                    isScreenInteractiveState = true
                    lastActiveTimestamp = SystemClock.elapsedRealtime()
                    updateOngoingNotification()
                }
                Intent.ACTION_SCREEN_OFF -> {
                    isScreenInteractiveState = false
                    lastActiveTimestamp = 0L
                    persistSeconds(childUsername, remainingSeconds)
                    updateOngoingNotification()
                }
                Intent.ACTION_USER_PRESENT -> {
                    isScreenInteractiveState = true
                    lastActiveTimestamp = SystemClock.elapsedRealtime()
                    updateOngoingNotification()
                }
            }
        }
    }

    private fun isScreenInteractive(): Boolean {
        return try {
            val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
            val interactive = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT_WATCH) {
                powerManager?.isInteractive ?: true
            } else {
                @Suppress("DEPRECATION")
                powerManager?.isScreenOn ?: true
            }
            isScreenInteractiveState = interactive
            interactive
        } catch (_: Exception) {
            true
        }
    }

    private fun persistSeconds(username: String, secs: Int) {
        if (username.isEmpty()) return
        try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            prefs.edit().putLong("flutter.remaining_seconds_$username", secs.toLong()).apply()
        } catch (_: Exception) {}
    }

    private fun persistLockState(username: String, locked: Boolean) {
        if (username.isEmpty()) return
        try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            prefs.edit().putBoolean("flutter.device_locked_$username", locked).apply()
        } catch (_: Exception) {}
    }

    private fun getPersistedSeconds(username: String, defaultSecs: Int): Int {
        if (username.isEmpty()) return defaultSecs
        return try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            val key = "flutter.remaining_seconds_$username"
            if (prefs.contains(key)) {
                try {
                    prefs.getLong(key, defaultSecs.toLong()).toInt()
                } catch (_: Exception) {
                    prefs.getInt(key, defaultSecs)
                }
            } else {
                defaultSecs
            }
        } catch (_: Exception) {
            defaultSecs
        }
    }

    private fun getPersistedLockState(username: String): Boolean {
        if (username.isEmpty()) return false
        return try {
            val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            prefs.getBoolean("flutter.device_locked_$username", false)
        } catch (_: Exception) {
            false
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        instance = this
        createNotificationChannels()

        val powerManager = getSystemService(Context.POWER_SERVICE) as? PowerManager
        isScreenInteractiveState = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT_WATCH) {
            powerManager?.isInteractive ?: true
        } else {
            @Suppress("DEPRECATION")
            powerManager?.isScreenOn ?: true
        }

        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_SCREEN_ON)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_USER_PRESENT)
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                registerReceiver(screenReceiver, filter, Context.RECEIVER_EXPORTED)
            } else {
                registerReceiver(screenReceiver, filter)
            }
        } catch (_: Exception) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    registerReceiver(screenReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
                } else {
                    registerReceiver(screenReceiver, filter)
                }
            } catch (_: Exception) {}
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_START

        when (action) {
            ACTION_START -> {
                val user = intent?.getStringExtra(EXTRA_USERNAME) ?: childUsername
                val secs = intent?.getIntExtra(EXTRA_SECONDS, remainingSeconds) ?: remainingSeconds
                if (user.isNotEmpty()) childUsername = user

                // If service is already running in PLAYING state and device is NOT locked with playtime remaining,
                // preserve the ongoing active countdown in memory!
                if (isServiceRunning && lockState == LockState.PLAYING && !isDeviceLocked && remainingSeconds > 0) {
                    lastActiveTimestamp = if (isScreenInteractive()) SystemClock.elapsedRealtime() else 0L
                    updateOngoingNotification()
                    return START_STICKY
                }

                val persistedLocked = getPersistedLockState(childUsername)
                val persistedSecs = getPersistedSeconds(childUsername, secs)

                if (isScheduledFreeSpace) {
                    lockState = LockState.PLAYING
                    isDeviceLocked = false
                    isQuizActive = false
                    remainingSeconds = 24 * 3600
                } else if (persistedLocked || secs <= 0 || persistedSecs <= 0) {
                    lockState = LockState.LOCKED
                    isDeviceLocked = true
                    remainingSeconds = 0
                    persistLockState(childUsername, true)
                    persistSeconds(childUsername, 0)
                } else {
                    lockState = LockState.PLAYING
                    isDeviceLocked = false
                    isQuizActive = false
                    remainingSeconds = persistedSecs
                }
                isServiceRunning = true
                lastActiveTimestamp = if (isScreenInteractive() && lockState == LockState.PLAYING) SystemClock.elapsedRealtime() else 0L

                startForeground(NOTIFICATION_ID, buildOngoingNotification())
                startTicker()
            }
            ACTION_UPDATE_SECONDS -> {
                val secs = intent?.getIntExtra(EXTRA_SECONDS, remainingSeconds) ?: remainingSeconds
                remainingSeconds = secs
                lastActiveTimestamp = if (isScreenInteractive() && lockState == LockState.PLAYING) SystemClock.elapsedRealtime() else 0L
                persistSeconds(childUsername, remainingSeconds)
                if (isScheduledFreeSpace) {
                    performUnlock(24 * 3600)
                } else if (remainingSeconds <= 0) {
                    performLockNow()
                } else {
                    performUnlock(secs)
                }
            }
            ACTION_LOCK -> {
                if (!isScheduledFreeSpace) {
                    performLockNow()
                }
            }
            ACTION_UNLOCK -> {
                val secs = intent?.getIntExtra(EXTRA_SECONDS, 60 * 60) ?: (60 * 60)
                performUnlock(secs)
            }
            ACTION_HIDE_OVERLAY -> {
                removeOverlayView()
            }
            ACTION_STOP -> {
                stopTicker()
                removeOverlayView()
                cancelAlertNotification()
                stopForeground(true)
                stopSelf()
            }
        }

        return START_STICKY
    }

    private fun startTicker() {
        stopTicker()
        lastActiveTimestamp = if (isScreenInteractive() && lockState == LockState.PLAYING) SystemClock.elapsedRealtime() else 0L
        tickerRunnable = object : Runnable {
            override fun run() {
                if (!isServiceRunning) return

                if (isScheduledFreeSpace) {
                    lastActiveTimestamp = 0L
                    updateOngoingNotification()
                    handler.postDelayed(this, 5000)
                    return
                }

                tickerLoopCount++
                if (tickerLoopCount % 2 == 0) {
                    pollCloudCommandsAsync()
                }

                // Media Suppression for YouTube PiP & Background Audio (QA #10 & QA #11)
                if (lockState == LockState.LOCKED || lockState == LockState.GRACE_PERIOD || isQuizActive) {
                    val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    if (audioManager?.isMusicActive == true) {
                        pauseMediaPlayback()
                    }
                }

                when (lockState) {
                    LockState.PLAYING -> {
                        // Point 1: Fairplay Active Screen Session!
                        // Countdown only decrements when child's screen is ON and interactive.
                        val interactive = isScreenInteractive()
                        if (!interactive) {
                            // Screen is OFF / device locked in pocket -> session countdown paused!
                            lastActiveTimestamp = 0L
                            handler.postDelayed(this, 1000)
                            return
                        }

                        val now = SystemClock.elapsedRealtime()
                        if (lastActiveTimestamp > 0L) {
                            val elapsedMillis = now - lastActiveTimestamp
                            val elapsedSecs = (elapsedMillis / 1000L).toInt()
                            if (elapsedSecs > 0) {
                                remainingSeconds = maxOf(0, remainingSeconds - elapsedSecs)
                                lastActiveTimestamp += elapsedSecs * 1000L
                                if (remainingSeconds % 5 == 0 || remainingSeconds <= 10) {
                                    persistSeconds(childUsername, remainingSeconds)
                                    updateOngoingNotification()
                                }
                                if (remainingSeconds <= 0) {
                                    lastActiveTimestamp = 0L
                                    persistSeconds(childUsername, 0)
                                    persistLockState(childUsername, true)
                                    performLockNow()
                                }
                            }
                        } else {
                            lastActiveTimestamp = now
                        }
                    }
                    LockState.GRACE_PERIOD, LockState.LOCKED -> {
                        lastActiveTimestamp = 0L
                        // Point 4: In locked state, if child left Fatherhood to home or other apps:
                        // Show overlay view to block games / YouTube
                        if (!isAppInForeground && overlayView == null &&
                            (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this@MdmForegroundService))) {
                            showOverlayView()
                        }
                    }
                }

                // Point 4: If quiz is active but child pressed Home or switched apps (!isAppInForeground):
                // Show the overlay view immediately to prevent escaping the quiz!
                if (isQuizActive && !isAppInForeground && overlayView == null &&
                    (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this@MdmForegroundService))) {
                    showOverlayView()
                }

                handler.postDelayed(this, 1000)
            }
        }
        handler.post(tickerRunnable!!)
    }

    private fun stopTicker() {
        tickerRunnable?.let { handler.removeCallbacks(it) }
        tickerRunnable = null
    }

    /**
     * Pauses any active media playback (e.g. YouTube, Spotify), mutes media stream,
     * and requests exclusive audio focus so minimized / PiP videos cannot continue playing.
     */
    private fun pauseMediaPlayback() {
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return

            // 1. Instantly mute STREAM_MUSIC so child CANNOT hear YouTube
            try {
                audioManager.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_MUTE, 0)
            } catch (_: Exception) {}

            // 2. Dispatch global media pause keys
            audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_DOWN, KeyEvent.KEYCODE_MEDIA_PAUSE))
            audioManager.dispatchMediaKeyEvent(KeyEvent(KeyEvent.ACTION_UP, KeyEvent.KEYCODE_MEDIA_PAUSE))

            // 3. Request exclusive transient Audio Focus
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (audioFocusRequest == null) {
                    val playbackAttributes = AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                    audioFocusRequest = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE)
                        .setAudioAttributes(playbackAttributes)
                        .setAcceptsDelayedFocusGain(false)
                        .setOnAudioFocusChangeListener { focusChange ->
                            if (focusChange == AudioManager.AUDIOFOCUS_LOSS ||
                                focusChange == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
                                if (isDeviceLocked || isQuizActive) {
                                    handler.postDelayed({ pauseMediaPlayback() }, 500)
                                }
                            }
                        }
                        .build()
                }
                audioFocusRequest?.let { audioManager.requestAudioFocus(it) }
            } else {
                @Suppress("DEPRECATION")
                audioManager.requestAudioFocus(
                    null,
                    AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_EXCLUSIVE
                )
            }
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun releaseMediaPlaybackFocus() {
        try {
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager ?: return
            try {
                audioManager.adjustStreamVolume(AudioManager.STREAM_MUSIC, AudioManager.ADJUST_UNMUTE, 0)
            } catch (_: Exception) {}

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
                audioFocusRequest = null
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(null)
            }
        } catch (_: Exception) {}
    }

    /**
     * Polls the cloud sync topic directly from the native service so remote commands from Parent
     * ("Kunci Kuis Sekarang" & Free Space Approval) are executed instantly even if Flutter is in background.
     */
    private fun pollCloudCommandsAsync() {
        if (isPollingCloud || childUsername.isEmpty()) return
        isPollingCloud = true

        Thread {
            try {
                val url = java.net.URL("https://ntfy.sh/fatherhood_fs_production_few24/json?poll=1&since=10m")
                val conn = url.openConnection() as java.net.HttpURLConnection
                conn.connectTimeout = 4000
                conn.readTimeout = 4000
                conn.requestMethod = "GET"
                conn.doInput = true

                if (conn.responseCode == 200) {
                    val reader = java.io.BufferedReader(java.io.InputStreamReader(conn.inputStream))
                    var line: String? = reader.readLine()
                    while (line != null) {
                        if (line.isNotBlank()) {
                            try {
                                val event = org.json.JSONObject(line)
                                if (event.optString("event") == "message") {
                                    val rawMsg = event.optString("message", "")
                                    if (rawMsg.isNotEmpty()) {
                                        val msg = org.json.JSONObject(rawMsg)
                                        val type = msg.optString("type")
                                        val targetUser = msg.optString("childUsername")

                                        if (targetUser == childUsername) {
                                            val ts = msg.optLong("timestamp", 0L)

                                            // 1. Direct Lock or Time Adjustment from Parent
                                            if (type == "TIME_ADJUSTMENT" || type == "DIRECT_LOCK") {
                                                val remSecs = msg.optInt("remainingSeconds", 0)
                                                val isLock = msg.optBoolean("isLockNow", remSecs <= 0) || remSecs <= 0

                                                if (isLock) {
                                                    // CRITICAL FIX: Only lock if this command is newer than last unlock!
                                                    if (ts > lastUnlockTimestamp && ts > lastProcessedAdjustmentTs) {
                                                        lastProcessedAdjustmentTs = ts
                                                        handler.post {
                                                            if (lockState == LockState.PLAYING) {
                                                                performLockNow()
                                                            }
                                                        }
                                                    }
                                                } else {
                                                    if (ts > lastProcessedAdjustmentTs) {
                                                        lastProcessedAdjustmentTs = ts
                                                        handler.post {
                                                            performUnlock(remSecs)
                                                        }
                                                    }
                                                }
                                            } else if (type == "APPROVAL") {
                                                // 2. Free Space Approval from Parent
                                                val durMins = msg.optInt("durationMinutes", 30)
                                                if (ts > lastProcessedApprovalTs) {
                                                    lastProcessedApprovalTs = ts
                                                    handler.post {
                                                        performUnlock(durMins * 60)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            } catch (_: Exception) {}
                        }
                        line = reader.readLine()
                    }
                    reader.close()
                }
                conn.disconnect()
            } catch (_: Exception) {
                // Ignore network errors - will retry next poll cycle
            } finally {
                isPollingCloud = false
            }
        }.start()
    }

    /**
     * Instantly locks device, mutes media, shows overlay, and pushes Quiz.
     * ZERO DELAY.
     */
    private fun performLockNow() {
        if (isScheduledFreeSpace) return
        if (lockState == LockState.LOCKED && overlayView != null) return

        lockState = LockState.LOCKED
        isDeviceLocked = true
        remainingSeconds = 0
        lastActiveTimestamp = 0L
        persistLockState(childUsername, true)
        persistSeconds(childUsername, 0)

        updateOngoingNotification()
        executeQuizPush()
    }

    /**
     * Executes the direct push to the quiz screen.
     * Uses Full Screen Intent Notification + Activity launch + Fullscreen Overlay.
     */
    private fun executeQuizPush() {
        pauseMediaPlayback()

        val launchIntent = createQuizLaunchIntent()
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val fullScreenPendingIntent = PendingIntent.getActivity(this, 101, launchIntent, flags)

        // Post high-priority alert notification with Full Screen Intent so Android OS brings MainActivity to foreground over YouTube!
        val alertNotification = NotificationCompat.Builder(this, CHANNEL_ALERT_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("⏰ Waktu Bermain Habis! Kuis Dimulai")
            .setContentText("Selesaikan kuis belajar untuk melanjutkan aktivitas.")
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setFullScreenIntent(fullScreenPendingIntent, true)
            .setContentIntent(fullScreenPendingIntent)
            .setOnlyAlertOnce(true)
            .setAutoCancel(true)
            .setColor(Color.parseColor("#4F46E5"))
            .build()

        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(ALERT_NOTIFICATION_ID, alertNotification)

        // Also try direct startActivity
        if (!isAppInForeground) {
            try {
                startActivity(launchIntent)
            } catch (e: Exception) {
                e.printStackTrace()
            }
            showOverlayView()
        }

        // Notify Flutter
        MainActivity.notifyScreenTimeExpired()
    }

    private fun performUnlock(newSeconds: Int) {
        lastUnlockTimestamp = System.currentTimeMillis()
        lastProcessedAdjustmentTs = lastUnlockTimestamp
        lockState = LockState.PLAYING
        isDeviceLocked = false
        isQuizActive = false
        remainingSeconds = if (newSeconds > 0) newSeconds else (60 * 60)
        lastActiveTimestamp = if (isScreenInteractive()) SystemClock.elapsedRealtime() else 0L
        persistLockState(childUsername, false)
        persistSeconds(childUsername, remainingSeconds)

        removeOverlayView()
        cancelAlertNotification()
        releaseMediaPlaybackFocus()
        updateOngoingNotification()
    }

    private fun cancelAlertNotification() {
        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.cancel(ALERT_NOTIFICATION_ID)
    }

    private fun createQuizLaunchIntent(): Intent {
        return Intent(this, MainActivity::class.java).apply {
            action = "TRIGGER_QUIZ"
            putExtra("ACTION", "TRIGGER_QUIZ")
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }
    }

    private fun createFreeSpaceLaunchIntent(): Intent {
        return Intent(this, MainActivity::class.java).apply {
            action = "OPEN_FREE_SPACE"
            putExtra("ACTION", "OPEN_FREE_SPACE")
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }
    }

    /**
     * Shows a floating overlay window over other apps (e.g. YouTube).
     * Features:
     * - "Mengerjakan Soal" button (opens Quiz directly)
     * - "Free Space (FS2)" button (opens Free Space OTP dialog immediately)
     */
    private fun showOverlayView() {
        if (overlayView != null) return
        if (isAppInForeground) return // NEVER cover when Fatherhood is actively in foreground!
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) return

        pauseMediaPlayback()

        try {
            val windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val layoutType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_SYSTEM_ALERT
            }

            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                layoutType,
                WindowManager.LayoutParams.FLAG_FULLSCREEN or
                        WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                        WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                        WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.CENTER
            }

            val layout = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                gravity = Gravity.CENTER
                setBackgroundColor(Color.parseColor("#FA0F172A")) // Opaque dark theme overlay
                setPadding(36, 40, 36, 40)
                isClickable = true
                isFocusable = true

                // App Icon
                val iconView = ImageView(context).apply {
                    setImageResource(R.mipmap.ic_launcher)
                    layoutParams = LinearLayout.LayoutParams(160, 160).apply {
                        bottomMargin = 24
                    }
                }
                addView(iconView)

                // Title
                val titleView = TextView(context).apply {
                    text = if (isQuizActive) "Kuis Belum Selesai! 📝" else "Waktu Bermain Habis! ⏰"
                    setTextColor(Color.WHITE)
                    textSize = 22f
                    typeface = Typeface.DEFAULT_BOLD
                    gravity = Gravity.CENTER
                }
                addView(titleView)

                // Subtitle
                val subtitleView = TextView(context).apply {
                    text = if (isQuizActive) {
                        "Kamu harus menyelesaikan kuis belajar terlebih dahulu untuk dapat menggunakan aplikasi lain."
                    } else {
                        "Yuk, selesaikan kuis belajar dulu sebelum bermain lagi atau minta izin Free Space ke Orang Tua."
                    }
                    setTextColor(Color.parseColor("#CBD5E1"))
                    textSize = 13f
                    gravity = Gravity.CENTER
                    layoutParams = LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    ).apply {
                        topMargin = 12
                        bottomMargin = 32
                    }
                }
                addView(subtitleView)

                // Action Buttons Row: [Mengerjakan Soal / Lanjutkan Kuis] & [Free Space (FS2)]
                val buttonsRow = LinearLayout(context).apply {
                    orientation = LinearLayout.HORIZONTAL
                    gravity = Gravity.CENTER
                    layoutParams = LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.MATCH_PARENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT
                    )

                    // Button 1: Mengerjakan Soal / Lanjutkan Kuis
                    val btnQuiz = Button(context).apply {
                        text = if (isQuizActive) "Lanjutkan Kuis ✏️" else "Mengerjakan Soal ✏️"
                        setTextColor(Color.WHITE)
                        textSize = 13f
                        typeface = Typeface.DEFAULT_BOLD
                        setBackgroundColor(Color.parseColor("#4F46E5"))
                        layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                            rightMargin = 10
                        }
                        setOnClickListener {
                            removeOverlayView()
                            isAppInForeground = true
                            isQuizActive = true
                            val launchIntent = createQuizLaunchIntent()
                            try {
                                startActivity(launchIntent)
                            } catch (e: Exception) {
                                e.printStackTrace()
                            }
                            MainActivity.notifyScreenTimeExpired()
                        }
                    }
                    addView(btnQuiz)

                    // Button 2: Free Space (FS2)
                    val btnFreeSpace = Button(context).apply {
                        text = "Free Space 🔑"
                        setTextColor(Color.WHITE)
                        textSize = 13f
                        typeface = Typeface.DEFAULT_BOLD
                        setBackgroundColor(Color.parseColor("#059669")) // Accent Green
                        layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f).apply {
                            leftMargin = 10
                        }
                        setOnClickListener {
                            removeOverlayView()
                            isAppInForeground = true
                            val freeSpaceIntent = createFreeSpaceLaunchIntent()
                            try {
                                startActivity(freeSpaceIntent)
                            } catch (e: Exception) {
                                e.printStackTrace()
                            }
                            MainActivity.openFreeSpaceDialog()
                        }
                    }
                    addView(btnFreeSpace)
                }
                addView(buttonsRow)
            }

            windowManager.addView(layout, params)
            overlayView = layout
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun removeOverlayView() {
        overlayView?.let { view ->
            try {
                val windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
                windowManager.removeView(view)
            } catch (e: Exception) {
                e.printStackTrace()
            }
            overlayView = null
        }
    }

    private fun buildOngoingNotification(): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentPendingIntent = PendingIntent.getActivity(this, 100, launchIntent, flags)

        val minutes = remainingSeconds / 60
        val seconds = remainingSeconds % 60
        val timeStr = String.format("%02d:%02d", minutes, seconds)

        val title = if (isScheduledFreeSpace) {
            "🎓 Jadwal Sekolah Bebas Kuis Aktif"
        } else if (isDeviceLocked) {
            "🔒 Waktu Bermain Habis - Kuis Fatherhood Aktif"
        } else if (!isScreenInteractive()) {
            "⏸️ Fatherhood MDM: Sesi Layar Jeda ($timeStr)"
        } else {
            "🎮 Fatherhood MDM: Waktu Bermain $timeStr"
        }

        val text = if (isScheduledFreeSpace) {
            "Hari ini bebas kuis untuk kegiatan belajar di sekolah."
        } else if (isDeviceLocked) {
            "Selesaikan kuis belajar sekarang untuk membuka device."
        } else if (!isScreenInteractive()) {
            "Layar mati. Hitungan mundur waktu bermain dijeda di $timeStr."
        } else {
            "Sisa waktu bermain: $timeStr menit. Jangan lupa belajar yaa!"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setContentIntent(contentPendingIntent)
            .setColor(Color.parseColor("#4F46E5"))
            .build()
    }

    private fun updateOngoingNotification() {
        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(NOTIFICATION_ID, buildOngoingNotification())
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            // Ongoing Channel
            val ongoingChannel = NotificationChannel(
                CHANNEL_ID,
                "Fatherhood MDM Screen Time",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Notifikasi status waktu bermain anak"
                setShowBadge(false)
            }
            notificationManager.createNotificationChannel(ongoingChannel)

            // Alert / Quiz Interception Channel
            val defaultSoundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttributes = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_ALARM)
                .build()

            val alertChannel = NotificationChannel(
                CHANNEL_ALERT_ID,
                "Fatherhood Kuis Interceptor",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Peringatan waktu habis & pembukaan kuis otomatis di atas aplikasi lain"
                enableVibration(true)
                setSound(defaultSoundUri, audioAttributes)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            notificationManager.createNotificationChannel(alertChannel)
        }
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(screenReceiver)
        } catch (_: Exception) {}
        isServiceRunning = false
        stopTicker()
        removeOverlayView()
        cancelAlertNotification()
        instance = null
        super.onDestroy()
    }
}
