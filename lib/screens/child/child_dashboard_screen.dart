import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/settings_model.dart';
import '../../services/storage_service.dart';
import '../../services/firestore_service.dart';
import '../../services/mdm_service.dart';
import '../../services/free_space_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/stat_card.dart';
import '../../main.dart';
import '../auth/login_screen.dart';
import 'quiz_interceptor_screen.dart';
import 'free_space_request_dialog.dart';
import '../common/quiz_score_history_dialog.dart';

class ChildDashboardScreen extends StatefulWidget {
  final UserModel user;

  const ChildDashboardScreen({super.key, required this.user});

  @override
  State<ChildDashboardScreen> createState() => _ChildDashboardScreenState();
}

class _ChildDashboardScreenState extends State<ChildDashboardScreen>
    with WidgetsBindingObserver {
  final _storage = StorageService();
  final _firestore = FirestoreService();
  Timer? _countdownTimer;
  Timer? _settingsSyncTimer;
  StreamSubscription? _freeSpaceSub;
  StreamSubscription? _deviceUnlockedSub;
  StreamSubscription? _childProfileSub;
  int _remainingSeconds = 60 * 60;
  int? _lastScore;
  bool _hasOverlayPermission = true;
  bool _isDeviceAdminActive = true;
  bool _isAccessibilityEnabled = true;
  bool _antiUninstallLocked = true;
  bool _isScheduledFreeSpace = false;
  bool _isFreeSpaceDialogOpen = false;
  int _lastAppliedAdjustmentTimestamp = 0;
  int _lastUnlockTimestamp = DateTime.now().millisecondsSinceEpoch;
  DateTime? _lastQuizTriggerTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _freeSpaceSub = MdmService.onOpenFreeSpace.listen((_) {
      if (mounted) _openFreeSpaceDialog();
    });
    _deviceUnlockedSub = MdmService.onDeviceUnlocked.listen((_) {
      if (mounted) _loadState();
    });
    _antiUninstallLocked = widget.user.antiUninstallLocked;
    _startAntiUninstallSync();
    _checkOverlayPermission();
    _loadState();
    _startSettingsSyncPolling();
  }

  void _startAntiUninstallSync() {
    MdmService.setAntiUninstallEnabled(_antiUninstallLocked);
    _childProfileSub = _firestore.streamUserProfile(widget.user.id).listen((remoteUser) async {
      if (remoteUser == null) return;
      final locked = remoteUser.antiUninstallLocked;
      if (mounted) {
        setState(() => _antiUninstallLocked = locked);
      }
      if (locked) {
        await MdmService.setAntiUninstallEnabled(true);
      } else {
        await MdmService.setAntiUninstallEnabled(false);
        await MdmService.disableDeviceAdmin();
      }
      await _checkOverlayPermission();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _settingsSyncTimer?.cancel();
    _freeSpaceSub?.cancel();
    _deviceUnlockedSub?.cancel();
    _childProfileSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkOverlayPermission();
      if (!isQuizInterceptorOpen) {
        _loadState();
      }
    }
  }

  Future<void> _checkOverlayPermission() async {
    final granted = await MdmService.checkOverlayPermission();
    final adminActive = await MdmService.isDeviceAdminActive();
    final accEnabled = await MdmService.isAccessibilityServiceEnabled();
    if (mounted) {
      setState(() {
        _hasOverlayPermission = granted;
        _isDeviceAdminActive = adminActive;
        _isAccessibilityEnabled = accEnabled;
      });
    }
  }

  Future<void> _loadState() async {
    final settings = await _storage.getSettings();
    final isScheduled = SettingsModel.isTodayFreeSpace(settings.scheduleFreeSpaceDays);
    final score = await _storage.getLastQuizScore(widget.user.username);

    setState(() {
      _isScheduledFreeSpace = isScheduled;
      _lastScore = score;
    });

    await MdmService.setScheduledFreeSpace(isScheduled);

    if (isScheduled) {
      // Free Space for School Day is active all day (00:00 - 23:59)
      _countdownTimer?.cancel();
      await _storage.setDeviceLocked(widget.user.username, false);
      await MdmService.unlockDevice(24 * 3600);
      setState(() {
        _remainingSeconds = 24 * 3600;
      });
      return;
    }

    final locked = await _storage.isDeviceLocked(widget.user.username);
    final maxSecs = settings.intervalMinutes * 60;
    int secs = await MdmService.getRemainingSeconds();

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final justUnlocked = (nowMs - _lastUnlockTimestamp) < 15000;

    // Only lock if device is marked locked AND remaining seconds is genuinely exhausted (<= 0) AND not just unlocked!
    if (locked && secs <= 0 && !justUnlocked) {
      setState(() {
        _remainingSeconds = 0;
      });
      await MdmService.startService(
        childUsername: widget.user.username,
        remainingSeconds: 0,
      );
      if (!isQuizInterceptorOpen) {
        _triggerQuizInterception();
      }
      return;
    }

    // Auto-heal: If storage had locked=true but secs is still positive, unmark locked!
    if (locked && (secs > 0 || justUnlocked)) {
      await _storage.setDeviceLocked(widget.user.username, false);
    }

    if (secs <= 0 || secs == 30 * 60) {
      secs = await _storage.getRemainingSeconds(widget.user.username);
    }

    // Only if unlocked AND secs is still <= 0, or legacy 30m, reset to default interval
    if (secs <= 0 || (secs == 30 * 60 && settings.intervalMinutes == 60)) {
      secs = maxSecs;
      await _storage.setRemainingSeconds(widget.user.username, secs);
      await MdmService.unlockDevice(secs);
    } else {
      await _storage.setRemainingSeconds(widget.user.username, secs);
    }

    setState(() {
      _remainingSeconds = secs;
    });

    // Start or sync native MDM service
    await MdmService.startService(
      childUsername: widget.user.username,
      remainingSeconds: secs,
    );

    _startDeviceTimer();
  }

  void _startSettingsSyncPolling() {
    _settingsSyncTimer?.cancel();
    _settingsSyncTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      try {
        // 1. Check cloud settings update
        final cloudSettings = await FreeSpaceSyncService.fetchCloudSettings();
        if (cloudSettings != null && mounted) {
          final currentSettings = await _storage.getSettings();
          bool needReload = false;

          if (cloudSettings.intervalMinutes != currentSettings.intervalMinutes) {
            needReload = true;
          }

          final currentDays = currentSettings.scheduleFreeSpaceDays;
          final cloudDays = cloudSettings.scheduleFreeSpaceDays;
          if (currentDays.length != cloudDays.length ||
              !currentDays.every((d) => cloudDays.contains(d))) {
            needReload = true;
          }

          if (needReload) {
            await _storage.saveSettings(cloudSettings);
            _loadState();
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Pengaturan / Jadwal diperbarui oleh Orang Tua!'),
                  backgroundColor: AppColors.accentGreen,
                  duration: Duration(seconds: 2),
                ),
              );
            }
          }
        }

        // 2. Check cloud real-time playtime adjustment from Parent (Point 4)
        final cloudAdjustment = await FreeSpaceSyncService.fetchLatestTimeAdjustment(widget.user.username);
        if (cloudAdjustment != null && mounted) {
          final ts = cloudAdjustment['timestamp'] as int;
          final adjSecs = cloudAdjustment['remainingSeconds'] as int;
          final isLockNow = cloudAdjustment['isLockNow'] == true || adjSecs <= 0;

          if (ts > _lastUnlockTimestamp && ts > _lastAppliedAdjustmentTimestamp) {
            _lastAppliedAdjustmentTimestamp = ts;
            await _storage.setRemainingSeconds(widget.user.username, adjSecs);

            if (isLockNow) {
              await _storage.setDeviceLocked(widget.user.username, true);
              await MdmService.lockDeviceNow();
              _triggerQuizInterception();
            } else {
              _lastUnlockTimestamp = DateTime.now().millisecondsSinceEpoch;
              await _storage.setDeviceLocked(widget.user.username, false);
              await MdmService.unlockDevice(adjSecs);
              _loadState();
            }

            if (mounted) {
              final mins = (adjSecs / 60).round();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isLockNow
                        ? 'Waktu bermain telah diakhiri oleh Orang Tua. Saatnya kuis! 🔒'
                        : 'Orang Tua memperbarui sisa waktu bermain menjadi $mins menit! ⏱️',
                  ),
                  backgroundColor: isLockNow ? AppColors.gradePoor : AppColors.accentGreen,
                ),
              );
            }
          }
        }

        // 3. Check for Free Space approvals from Parent in real-time
        final cloudRequests = await FreeSpaceSyncService.fetchCloudRequests();
        final pendingApproved = cloudRequests.where(
          (r) =>
              (r.childUsername == widget.user.username || r.childId == widget.user.id) &&
              r.isApproved &&
              !r.isUsed,
        ).toList();

        if (pendingApproved.isNotEmpty && mounted) {
          final approvedReq = pendingApproved.first;
          final grantedMins = approvedReq.durationMinutes ?? 30;
          final grantedSecs = grantedMins * 60;

          // Mark used in cloud and local storage
          final used = approvedReq.copyWith(isUsed: true);
          await _storage.updateFreeSpaceRequest(used);
          await FreeSpaceSyncService.broadcastUsed(otpCode: approvedReq.otpCode);

          await _storage.setRemainingSeconds(widget.user.username, grantedSecs);
          await _storage.setDeviceLocked(widget.user.username, false);
          await MdmService.unlockDevice(grantedSecs);
          _loadState();

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('🎉 Free Space telah disahkan Ayah/Bunda! Akses bermain dibuka $grantedMins menit.'),
                backgroundColor: AppColors.accentGreen,
                duration: const Duration(seconds: 4),
              ),
            );
          }
        }
      } catch (_) {}
    });
  }

  void _startDeviceTimer() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      if (_isScheduledFreeSpace) {
        timer.cancel();
        return;
      }

      // Single source of truth: Query remaining seconds directly from Native Service!
      final nativeSecs = await MdmService.getRemainingSeconds();
      if (!mounted) return;

      setState(() {
        _remainingSeconds = nativeSecs;
      });

      if (nativeSecs <= 0) {
        timer.cancel();
        await _storage.setRemainingSeconds(widget.user.username, 0);
        await _storage.setDeviceLocked(widget.user.username, true);
        await MdmService.lockDeviceNow();
        if (!isQuizInterceptorOpen) {
          _triggerQuizInterception();
        }
      }
    });
  }

  void _triggerQuizInterception() {
    if (_isScheduledFreeSpace) return;
    final now = DateTime.now();
    if (_lastQuizTriggerTime != null && now.difference(_lastQuizTriggerTime!).inMilliseconds < 2500) {
      return; // Debounce to prevent rapid double-push flickering
    }
    if (isQuizInterceptorOpen) return;
    _lastQuizTriggerTime = now;
    isQuizInterceptorOpen = true;
    MdmService.lockDeviceNow();

    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => QuizInterceptorScreen(
          childUser: widget.user,
          onQuizPassed: ([int? grantedDurationSeconds]) async {
            final nowMs = DateTime.now().millisecondsSinceEpoch;
            _lastUnlockTimestamp = nowMs;
            _lastAppliedAdjustmentTimestamp = nowMs;
            isQuizInterceptorOpen = false;
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop(); // Dismiss interceptor cleanly
            }
            final settings = await _storage.getSettings();
            final durationSeconds = grantedDurationSeconds ?? (settings.intervalMinutes * 60);
            await _storage.setDeviceLocked(widget.user.username, false);
            await _storage.setRemainingSeconds(widget.user.username, durationSeconds);
            await MdmService.unlockDevice(durationSeconds);
            await _loadState();
          },
        ),
      ),
    ).then((_) {
      isQuizInterceptorOpen = false;
    });
  }

  void _startSimulation() {
    if (isQuizInterceptorOpen) return;
    isQuizInterceptorOpen = true;

    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => QuizInterceptorScreen(
          childUser: widget.user,
          isSimulation: true,
          onQuizPassed: ([int? grantedDurationSeconds]) {
            isQuizInterceptorOpen = false;
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
    ).then((_) {
      isQuizInterceptorOpen = false;
    });
  }

  void _openFreeSpaceDialog() {
    if (_isFreeSpaceDialogOpen) return;
    _isFreeSpaceDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => FreeSpaceRequestDialog(
        childUser: widget.user,
        onBypassGranted: (durationMinutes) async {
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          _lastUnlockTimestamp = nowMs;
          _lastAppliedAdjustmentTimestamp = nowMs;
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Free Space aktif selama $durationMinutes menit!'),
              backgroundColor: AppColors.accentGreen,
            ),
          );
          final durationSeconds = durationMinutes * 60;
          await _storage.setRemainingSeconds(widget.user.username, durationSeconds);
          await _storage.setDeviceLocked(widget.user.username, false);
          await MdmService.unlockDevice(durationSeconds);
          await _loadState();
        },
      ),
    ).then((_) {
      _isFreeSpaceDialogOpen = false;
    });
  }

  Future<void> _handleLogout() async {
    // 1. Check if lockout is active
    final lockoutUntil = await _storage.getLogoutLockoutUntil();
    if (lockoutUntil != null) {
      final now = DateTime.now();
      if (lockoutUntil.isAfter(now)) {
        final remainingSecs = lockoutUntil.difference(now).inSeconds;
        final mins = (remainingSecs / 60).ceil();
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.lock_clock_rounded, color: AppColors.gradePoor, size: 28),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Logout Terkunci!',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                ),
              ],
            ),
            content: Text(
              'Terlalu banyak percobaan kata sandi salah. Demi keamanan anak, proses logout terkunci selama $mins menit lagi.',
              style: const TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Mengerti', style: TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        );
        return;
      } else {
        // Lockout expired, reset
        await _storage.setLogoutLockoutUntil(null);
        await _storage.setLogoutFailedAttempts(0);
      }
    }

    if (!mounted) return;

    // 2. Step 1: Confirmation Dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.help_outline_rounded, color: AppColors.primary, size: 26),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Keluar dari Fatherhood?',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
            ),
          ],
        ),
        content: const Text(
          'Apakah Anda yakin ingin logout? Pengawasan MDM Fatherhood akan dihentikan dan memerlukan kata sandi Orang Tua.',
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Lanjutkan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    // 3. Step 2: Parent Password Verification Modal
    await _showParentPasswordModal();
  }

  Future<void> _showParentPasswordModal() async {
    final passwordController = TextEditingController();
    bool obscurePassword = true;
    String? errorMessage;

    int failedAttempts = await _storage.getLogoutFailedAttempts();

    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          final attemptsRemaining = 3 - failedAttempts;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.shield_rounded, color: AppColors.primary, size: 24),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Verifikasi Orang Tua',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Masukkan kata sandi akun Orang Tua untuk mengonfirmasi logout dan menonaktifkan MDM.',
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: attemptsRemaining <= 1 ? const Color(0xFFFEF2F2) : AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: attemptsRemaining <= 1 ? AppColors.gradePoor.withOpacity(0.4) : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          attemptsRemaining <= 1 ? Icons.warning_amber_rounded : Icons.info_outline_rounded,
                          size: 16,
                          color: attemptsRemaining <= 1 ? AppColors.gradePoor : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Sisa percobaan: $attemptsRemaining dari 3 kali',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: attemptsRemaining <= 1 ? AppColors.gradePoor : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: obscurePassword,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Kata Sandi Orang Tua',
                      hintText: 'Masukkan sandi...',
                      prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscurePassword ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                          size: 20,
                        ),
                        onPressed: () {
                          setModalState(() {
                            obscurePassword = !obscurePassword;
                          });
                        },
                      ),
                      errorText: errorMessage,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Batal', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: () async {
                  final enteredPassword = passwordController.text.trim();
                  if (enteredPassword.isEmpty) {
                    setModalState(() {
                      errorMessage = 'Kata sandi tidak boleh kosong';
                    });
                    return;
                  }

                  final users = await _storage.getUsers();
                  final parentUsers = users.where((u) => u.isOrangTua).toList();
                  final isValid = parentUsers.any((u) => u.password == enteredPassword);

                  if (isValid) {
                    // Password correct! Reset failed attempts & lockout
                    await _storage.setLogoutFailedAttempts(0);
                    await _storage.setLogoutLockoutUntil(null);

                    if (!mounted) return;
                    Navigator.of(ctx).pop(); // Close dialog

                    // Perform logout
                    _settingsSyncTimer?.cancel();
                    _countdownTimer?.cancel();
                    await MdmService.stopService();
                    await _storage.setCurrentUser(null);
                    if (!mounted) return;
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Berhasil logout. Pengawasan MDM dinonaktifkan.'),
                        backgroundColor: AppColors.accentGreen,
                      ),
                    );
                  } else {
                    // Wrong password!
                    failedAttempts++;
                    await _storage.setLogoutFailedAttempts(failedAttempts);

                    if (failedAttempts >= 3) {
                      final lockoutUntil = DateTime.now().add(const Duration(minutes: 5));
                      await _storage.setLogoutLockoutUntil(lockoutUntil);

                      if (!mounted) return;
                      Navigator.of(ctx).pop(); // Close password dialog

                      // Show lockout warning
                      showDialog(
                        context: context,
                        builder: (alertCtx) => AlertDialog(
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          title: const Row(
                            children: [
                              Icon(Icons.lock_clock_rounded, color: AppColors.gradePoor, size: 28),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Akses Logout Dikunci!',
                                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                                ),
                              ),
                            ],
                          ),
                          content: const Text(
                            'Anda telah salah memasukkan kata sandi sebanyak 3 kali.\n\nUntuk mencegah upaya anak mematikan pengawasan, fitur logout dikunci selama 5 menit.',
                            style: TextStyle(fontSize: 14, color: AppColors.textSecondary, height: 1.4),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(alertCtx).pop(),
                              child: const Text('Mengerti', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      );
                    } else {
                      setModalState(() {
                        errorMessage = 'Kata sandi Orang Tua salah! (${3 - failedAttempts}x kesempatan)';
                        passwordController.clear();
                      });
                    }
                  }
                },
                child: const Text(
                  'Konfirmasi Logout',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatTime(int totalSeconds) {
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/images/fatherhood_app_icon.png',
                  width: 32,
                  height: 32,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Fatherhood',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded, color: AppColors.textSecondary),
            tooltip: 'Keluar',
            onPressed: _handleLogout,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Anti-Uninstall Protection Banner (shown until both Device Admin & Accessibility are active)
            if (_antiUninstallLocked && (!_isDeviceAdminActive || !_isAccessibilityEnabled)) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.primary, width: 1.4),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.security_rounded, color: AppColors.primary, size: 22),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Aktifkan Proteksi Anti-Uninstall (Setup Orang Tua)',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Aktifkan 2 izin ini agar aplikasi Fatherhood tidak dapat dihapus oleh anak tanpa izin Orang Tua:',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (!_isDeviceAdminActive)
                          ElevatedButton.icon(
                            onPressed: () => MdmService.requestDeviceAdmin(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.admin_panel_settings_rounded, size: 18),
                            label: const Text('1. Aktifkan Device Admin'),
                          ),
                        if (!_isAccessibilityEnabled)
                          ElevatedButton.icon(
                            onPressed: () => MdmService.requestAccessibilityPermission(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.secondary,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.accessibility_new_rounded, size: 18),
                            label: const Text('2. Aktifkan Proteksi Settings'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            // Overlay Permission Banner if not yet granted
            if (!_hasOverlayPermission) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFF59E0B), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withOpacity(0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706), size: 24),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Izin Tampilkan di Atas Aplikasi Lain',
                            style: TextStyle(
                              color: Color(0xFF92400E),
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'PENTING: Aktifkan izin ini agar Fatherhood dapat otomatis memunculkan kuis saat anak sedang menonton YouTube atau bermain game.',
                      style: TextStyle(fontSize: 12, color: Color(0xFF78350F), height: 1.35),
                    ),
                    const SizedBox(height: 10),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.settings_suggest_rounded, size: 16),
                      label: const Text('Aktifkan Izin Sekarang'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD97706),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                      ),
                      onPressed: () async {
                        await MdmService.requestOverlayPermission();
                      },
                    ),
                  ],
                ),
              ),
            ],

            // Scheduled Free Space School Banner (FS1)
            if (_isScheduledFreeSpace) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.accentGreen.withOpacity(0.5), width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.accentGreen.withOpacity(0.15),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.accentGreen.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school_rounded, color: AppColors.accentGreen, size: 28),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🎓 Jadwal Free Space Sekolah Aktif (${SettingsModel.getTodayName()})',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accentGreen,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Hari ini bebas kuis seharian (00:00 - 23:59) untuk menunjang kegiatan pembelajaran sekolah.',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFF065F46),
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Child Hero Profile Card
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: AppColors.funHeroGradient,
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        widget.user.usia == 6 ? '👦' : '🧒',
                        style: const TextStyle(fontSize: 34),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.user.nama,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.25),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Usia: ${widget.user.usia ?? 6} Tahun',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.25),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                widget.user.usia == 6 ? 'Kelas 1 SD' : 'Kelas 2 SD',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Screen Time Active Meter
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border, width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.timer_rounded, color: AppColors.primary, size: 20),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Waktu Bermain Tersisa',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _isScheduledFreeSpace ? const Color(0xFFE0E7FF) : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _isScheduledFreeSpace ? '🎓 Free Space' : 'MDM Aktif',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _isScheduledFreeSpace ? AppColors.primary : AppColors.accentGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        _isScheduledFreeSpace ? 'BEBAS' : _formatTime(_remainingSeconds),
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                          letterSpacing: -1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isScheduledFreeSpace ? 'Hari Belajar' : 'menit:detik',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isScheduledFreeSpace
                        ? 'Hari ini perangkat dibebaskan dari interupsi kuis agar anak dapat fokus belajar di sekolah.'
                        : 'Saat waktu habis, Fatherhood akan menyisipkan quiz belajar di atas YouTube/game secara otomatis.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 16),

                  // Quick test triggers
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.flash_on_rounded, size: 16),
                          label: const Text('Simulasi Waktu Habis'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: const BorderSide(color: AppColors.secondary),
                            foregroundColor: AppColors.secondary,
                          ),
                          onPressed: _startSimulation,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.vpn_key_rounded, size: 16),
                          label: const Text('Free Space'),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: AppColors.primary,
                          ),
                          onPressed: _openFreeSpaceDialog,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Stats Row
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    title: 'Nilai Terakhir',
                    value: _lastScore != null ? '$_lastScore' : '100',
                    subtitle: 'Lihat Riwayat ➔',
                    icon: Icons.star_rounded,
                    iconColor: AppColors.accentYellow,
                    onTap: () {
                      QuizScoreHistoryDialog.show(
                        context,
                        childUsername: widget.user.username,
                        childName: widget.user.nama,
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: StatCard(
                    title: 'Status MDM',
                    value: 'Terlindungi',
                    subtitle: 'Aktif Background',
                    icon: Icons.verified_user_rounded,
                    iconColor: AppColors.accentGreen,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Start Quiz Proactively Button
            CustomGradientButton(
              text: 'Mulai Quiz Sekarang (Asah Otak) 🚀',
              icon: Icons.play_arrow_rounded,
              onPressed: _triggerQuizInterception,
            ),
            const SizedBox(height: 24),

            // Subject Badges Explorer
            const Text(
              'Mata Pelajaran Aktif Hari Ini 📖',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _buildSubjectChip('Matematika', '📐', AppColors.accentYellow),
                _buildSubjectChip('Bahasa Inggris', '🔤', AppColors.accentCyan),
                _buildSubjectChip('PKN', '🇮🇩', AppColors.secondary),
                _buildSubjectChip('Bahasa Arab', '🕌', AppColors.accentGreen),
                _buildSubjectChip('Science', '🔬', AppColors.accentPurple),
                _buildSubjectChip('IPA', '🌿', const Color(0xFF059669)),
              ],
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildSubjectChip(String title, String emoji, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
