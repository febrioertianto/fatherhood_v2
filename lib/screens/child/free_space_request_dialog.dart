import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/free_space_model.dart';
import '../../services/storage_service.dart';
import '../../services/email_service.dart';
import '../../services/free_space_sync_service.dart';
import '../../services/mdm_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';

class FreeSpaceRequestDialog extends StatefulWidget {
  final UserModel childUser;
  final Function(int durationMinutes) onBypassGranted;

  const FreeSpaceRequestDialog({
    super.key,
    required this.childUser,
    required this.onBypassGranted,
  });

  @override
  State<FreeSpaceRequestDialog> createState() => _FreeSpaceRequestDialogState();
}

class _FreeSpaceRequestDialogState extends State<FreeSpaceRequestDialog> {
  final _storage = StorageService();
  final _otpController = TextEditingController();
  final _parentUsernameController = TextEditingController();

  List<UserModel> _parents = [];
  UserModel? _selectedParent;
  bool _isLoading = false;
  String? _errorMessage;
  String? _infoMessage;

  // Active request state
  FreeSpaceRequestModel? _currentActiveRequest;
  Timer? _countdownTimer;
  Timer? _cloudSyncTimer;
  int _secondsRemaining = 120; // 2 minutes expiry
  bool _isAutoUnlocking = false;

  // Rate Limiting
  int _requestsInWindow = 0;
  bool _isRateLimited = false;
  int _cooldownSecondsRemaining = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _loadParentsAndCheckLimits();
    _startCloudSyncPolling();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _cooldownTimer?.cancel();
    _cloudSyncTimer?.cancel();
    _otpController.dispose();
    _parentUsernameController.dispose();
    super.dispose();
  }

  void _startCloudSyncPolling() {
    _cloudSyncTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
      _pollCloudApproval();
    });
  }

  Future<void> _pollCloudApproval() async {
    if (_isAutoUnlocking) return;
    try {
      final cloudList = await FreeSpaceSyncService.fetchCloudRequests();
      FreeSpaceRequestModel? matched;

      if (_currentActiveRequest != null) {
        final found = cloudList.where((r) => r.otpCode == _currentActiveRequest!.otpCode).toList();
        if (found.isNotEmpty) {
          matched = found.first;
        }
      }

      // Fallback check: any approved unused request for this child
      if (matched == null || !matched.isApproved) {
        final forChild = cloudList.where(
          (r) =>
              (r.childUsername == widget.childUser.username || r.childId == widget.childUser.id) &&
              r.isApproved &&
              !r.isUsed,
        ).toList();
        if (forChild.isNotEmpty) {
          matched = forChild.first;
        }
      }

      if (matched != null && matched.isApproved && !matched.isUsed && mounted) {
        setState(() {
          _currentActiveRequest = matched;
          _otpController.text = matched!.otpCode;
          _isAutoUnlocking = true;
          _infoMessage =
              '🎉 Orang Tua TELAH MENGESAHKAN Free Space (${matched.durationMinutes ?? 30} Menit)!\nMembuka akses perangkat sekarang...';
          _errorMessage = null;
        });

        // 1. Mark used in local storage and cloud
        final updated = matched.copyWith(isUsed: true);
        await _storage.updateFreeSpaceRequest(updated);
        await FreeSpaceSyncService.broadcastUsed(otpCode: matched.otpCode);

        // 2. Unlock device in storage and native MDM
        final grantedMinutes = matched.durationMinutes ?? 30;
        await _storage.setRemainingSeconds(widget.childUser.username, grantedMinutes * 60);
        await _storage.setDeviceLocked(widget.childUser.username, false);
        await MdmService.unlockDevice(grantedMinutes * 60);

        // 3. Give delay for celebration feedback before navigating
        await Future.delayed(const Duration(milliseconds: 1200));
        if (mounted) {
          widget.onBypassGranted(grantedMinutes);
        }
      }
    } catch (_) {}
  }

  Future<void> _loadParentsAndCheckLimits() async {
    final users = await _storage.getUsers();
    final parentUsers = users.where((u) => u.isOrangTua).toList();

    // Check rate limit: max 3 requests within last 15 minutes
    final allRequests = await _storage.getFreeSpaceRequests();
    final childRequests = allRequests.where((r) => r.childId == widget.childUser.id).toList();

    final now = DateTime.now();
    final fifteenMinutesAgo = now.subtract(const Duration(minutes: 15));
    final recentRequests = childRequests.where((r) => r.createdAt.isAfter(fifteenMinutesAgo)).toList();

    setState(() {
      _parents = parentUsers;
      if (parentUsers.isNotEmpty) {
        _selectedParent = parentUsers.firstWhere(
          (p) => p.id == widget.childUser.idOrtu1,
          orElse: () => parentUsers.first,
        );
        _parentUsernameController.text = _selectedParent!.username;
      }
      _requestsInWindow = recentRequests.length;
      if (_requestsInWindow >= 3) {
        _isRateLimited = true;
        final oldestInWindow = recentRequests.last.createdAt;
        final cooldownExpires = oldestInWindow.add(const Duration(minutes: 15));
        _cooldownSecondsRemaining = cooldownExpires.difference(now).inSeconds;
        if (_cooldownSecondsRemaining > 0) {
          _startCooldownTimer();
        } else {
          _isRateLimited = false;
        }
      }
    });

    // Check if there is an active valid request for this child
    final active = childRequests.firstWhere(
      (r) => !r.isUsed && !r.isExpired,
      orElse: () => FreeSpaceRequestModel(
        id: '',
        childId: '',
        childUsername: '',
        childName: '',
        parentUsername: '',
        parentEmail: '',
        otpCode: '',
        createdAt: DateTime.now().subtract(const Duration(hours: 1)),
        expiresAt: DateTime.now().subtract(const Duration(hours: 1)),
      ),
    );

    if (active.id.isNotEmpty) {
      setState(() {
        _currentActiveRequest = active;
        _secondsRemaining = active.expiresAt.difference(DateTime.now()).inSeconds;
      });
      _startOtpCountdown();
    }
  }

  void _startCooldownTimer() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_cooldownSecondsRemaining > 1) {
        setState(() {
          _cooldownSecondsRemaining--;
        });
      } else {
        timer.cancel();
        setState(() {
          _isRateLimited = false;
          _requestsInWindow = 0;
        });
      }
    });
  }

  void _startOtpCountdown() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 1) {
        setState(() {
          _secondsRemaining--;
        });
      } else {
        timer.cancel();
        setState(() {
          _secondsRemaining = 0;
          _infoMessage = 'Kode 4 digit telah kadaluarsa (2 menit). Silakan minta kode baru.';
        });
      }
    });
  }

  Future<void> _requestNewCode() async {
    if (_isRateLimited) {
      setState(() {
        _errorMessage = 'Batas request tercapai (maks 3 kali). Silakan tunggu waktu cooldown.';
      });
      return;
    }

    if (_selectedParent == null) {
      setState(() {
        _errorMessage = 'Pilih akun Orang Tua terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    try {
      // 1. Generate 4 digit numeric OTP
      final random = Random();
      final otp = (1000 + random.nextInt(9000)).toString();

      final now = DateTime.now();
      final expiresAt = now.add(const Duration(minutes: 2));

      final request = FreeSpaceRequestModel(
        id: 'FS_${now.millisecondsSinceEpoch}',
        childId: widget.childUser.id,
        childUsername: widget.childUser.username,
        childName: widget.childUser.nama,
        parentUsername: _selectedParent!.username,
        parentEmail: _selectedParent!.email,
        otpCode: otp,
        createdAt: now,
        expiresAt: expiresAt,
        isApproved: false,
        isUsed: false,
      );

      // 2. Save request to local storage
      await _storage.addFreeSpaceRequest(request);

      // 3. Broadcast to cloud sync (instant delivery to HP Orang Tua)
      await FreeSpaceSyncService.broadcastRequest(request);

      // 4. Send email to parent via fatherhoodofficial24@gmail.com
      final emailSent = await EmailService.sendFreeSpaceOtp(
        recipientEmail: _selectedParent!.email,
        parentName: _selectedParent!.nama,
        childName: widget.childUser.nama,
        otpCode: otp,
      );

      setState(() {
        _currentActiveRequest = request;
        _secondsRemaining = 120;
        _requestsInWindow++;
        if (_requestsInWindow >= 3) {
          _isRateLimited = true;
          _cooldownSecondsRemaining = 15 * 60;
          _startCooldownTimer();
        }
        _infoMessage = emailSent
            ? 'Kode $otp telah dikirim ke email & aplikasi Orang Tua (${_selectedParent!.email})!'
            : 'Permintaan dibuat! Minta Ayah/Bunda mengesahkan di aplikasi (Kode: $otp).';
      });

      _startOtpCountdown();
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal membuat permintaan: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _submitOtpCode() async {
    final enteredCode = _otpController.text.trim();
    if (enteredCode.isEmpty || (enteredCode.length != 4 && enteredCode.length != 6)) {
      setState(() {
        _errorMessage = 'Masukkan 4 digit kode OTP atau 6 digit PIN darurat!';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Offline emergency 6-digit PIN check
      if (enteredCode.length == 6) {
        final activeOtp = _currentActiveRequest?.otpCode ?? '';
        bool verifiedOffline = false;
        int offlineDuration = 30;

        for (final dur in [15, 30, 45, 60]) {
          if (FreeSpaceSyncService.verifyOfflineBypassPin(enteredCode, activeOtp, dur)) {
            verifiedOffline = true;
            offlineDuration = dur;
            break;
          }
        }

        if (verifiedOffline) {
          await _storage.setRemainingSeconds(widget.childUser.username, offlineDuration * 60);
          await _storage.setDeviceLocked(widget.childUser.username, false);
          await MdmService.unlockDevice(offlineDuration * 60);
          widget.onBypassGranted(offlineDuration);
          return;
        } else {
          setState(() {
            _errorMessage = 'PIN darurat 6 digit salah!';
          });
          return;
        }
      }

      // Reload fresh requests from local storage and cloud sync
      final localRequests = await _storage.getFreeSpaceRequests();
      final cloudRequests = await FreeSpaceSyncService.fetchCloudRequests();

      final combined = <FreeSpaceRequestModel>[...cloudRequests, ...localRequests];
      final req = combined.firstWhere(
        (r) => r.otpCode == enteredCode,
        orElse: () => FreeSpaceRequestModel(
          id: '',
          childId: '',
          childUsername: '',
          childName: '',
          parentUsername: '',
          parentEmail: '',
          otpCode: '',
          createdAt: DateTime.now(),
          expiresAt: DateTime.now(),
        ),
      );

      if (req.id.isEmpty) {
        setState(() {
          _errorMessage = 'Kode 4 digit salah atau tidak terdaftar!';
        });
        return;
      }

      if (req.isUsed) {
        setState(() {
          _errorMessage = 'Kode ini sudah pernah digunakan!';
        });
        return;
      }

      if (req.isExpired && !req.isApproved) {
        setState(() {
          _errorMessage = 'Kode ini telah kadaluarsa (melewati 2 menit)! Silakan minta kode baru.';
        });
        return;
      }

      if (!req.isApproved) {
        setState(() {
          _errorMessage =
              'Kode belum disahkan oleh Orang Tua! Minta Ayah/Bunda menginput durasi dan mensubmit persetujuan di aplikasinya.';
        });
        return;
      }

      // Mark request as used
      final updatedReq = req.copyWith(isUsed: true);
      await _storage.updateFreeSpaceRequest(updatedReq);
      await FreeSpaceSyncService.broadcastUsed(otpCode: req.otpCode);

      final grantedMinutes = updatedReq.durationMinutes ?? 30;

      // Unlock device in storage and native MDM service
      await _storage.setRemainingSeconds(widget.childUser.username, grantedMinutes * 60);
      await _storage.setDeviceLocked(widget.childUser.username, false);
      await MdmService.unlockDevice(grantedMinutes * 60);

      widget.onBypassGranted(grantedMinutes);
    } catch (e) {
      setState(() {
        _errorMessage = 'Terjadi kesalahan validasi: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.vpn_key_rounded,
                        color: AppColors.primary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Free Space Akses',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Bypass Keamanan dengan Izin Orang Tua',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: AppColors.textMuted),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Auto-Unlocking Celebration Feedback
              if (_isAutoUnlocking) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.accentGreen, width: 2),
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
                      const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          color: AppColors.accentGreen,
                          strokeWidth: 3,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '🎉 PENGESAHAN DITERIMA!',
                              style: TextStyle(
                                color: AppColors.accentGreen,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Orang Tua telah mengesahkan Free Space ${_currentActiveRequest?.durationMinutes ?? 30} Menit. Membuka akses...',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Rate limit status & warning
              if (_isRateLimited) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.gradePoor.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_off_rounded, color: AppColors.gradePoor, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Batas Request Tercapai (Maks 3x)',
                              style: TextStyle(
                                color: AppColors.gradePoor,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Cooldown tersisa: ${_cooldownSecondsRemaining ~/ 60}m ${_cooldownSecondsRemaining % 60}s',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ] else ...[
                Text(
                  'Sisa request Free Space: ${3 - _requestsInWindow} dari 3 kali',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
              ],

              // Parent Selection
              const Text(
                '1. Pilih Akun Orang Tua:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                  color: AppColors.background,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<UserModel>(
                    value: _selectedParent,
                    isExpanded: true,
                    items: _parents.map((p) {
                      return DropdownMenuItem<UserModel>(
                        value: p,
                        child: Text('${p.nama} (@${p.username})'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() {
                        _selectedParent = val;
                        if (val != null) {
                          _parentUsernameController.text = val.username;
                        }
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Request Code Button
              ElevatedButton.icon(
                onPressed: (_isLoading || _isRateLimited) ? null : _requestNewCode,
                icon: const Icon(Icons.send_rounded, size: 16),
                label: Text(
                  _currentActiveRequest != null && _secondsRemaining > 0
                      ? 'Kirim Ulang Kode Sandi'
                      : 'Minta Kode Sandi (4 Digit)',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
              const SizedBox(height: 16),

              // Expiry Countdown Banner if active request exists
              if (_currentActiveRequest != null && _secondsRemaining > 0) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _currentActiveRequest!.isApproved
                        ? const Color(0xFFECFDF5)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _currentActiveRequest!.isApproved
                          ? AppColors.accentGreen
                          : AppColors.accentYellow,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _currentActiveRequest!.isApproved
                            ? Icons.check_circle_rounded
                            : Icons.alarm_rounded,
                        color: _currentActiveRequest!.isApproved
                            ? AppColors.accentGreen
                            : const Color(0xFFB45309),
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _currentActiveRequest!.isApproved
                              ? 'DISAHKAN OLEH ORANG TUA (${_currentActiveRequest!.durationMinutes} Menit)'
                              : 'Masa berlaku kode: ${_secondsRemaining ~/ 60}:${(_secondsRemaining % 60).toString().padLeft(2, '0')} menit',
                          style: TextStyle(
                            color: _currentActiveRequest!.isApproved
                                ? AppColors.accentGreen
                                : const Color(0xFF92400E),
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Feedback messages
              if (_infoMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.accentGreen.withOpacity(0.3)),
                  ),
                  child: Text(
                    _infoMessage!,
                    style: const TextStyle(
                      color: AppColors.accentGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.gradePoor.withOpacity(0.3)),
                  ),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      color: AppColors.gradePoor,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Entry OTP Field
              const Text(
                '2. Masukkan 4 Digit Kode dari Orang Tua:',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                  color: AppColors.primary,
                ),
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: '••••',
                  contentPadding: EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 16),

              // Submit Free Space Button
              CustomGradientButton(
                text: 'Buka Akses (Submit OTP)',
                icon: Icons.lock_open_rounded,
                isLoading: _isLoading,
                color: AppColors.accentGreen,
                onPressed: _submitOtpCode,
              ),
              const SizedBox(height: 8),

              // Helper tip
              const Text(
                'Catatan: Orang tua mengesahkan kode di aplikasi HP Orang Tua.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
