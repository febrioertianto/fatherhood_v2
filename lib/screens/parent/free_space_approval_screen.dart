import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/free_space_model.dart';
import '../../models/settings_model.dart';
import '../../services/storage_service.dart';
import '../../services/free_space_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';

class FreeSpaceApprovalScreen extends StatefulWidget {
  final UserModel currentUser;

  const FreeSpaceApprovalScreen({super.key, required this.currentUser});

  @override
  State<FreeSpaceApprovalScreen> createState() => _FreeSpaceApprovalScreenState();
}

class _FreeSpaceApprovalScreenState extends State<FreeSpaceApprovalScreen> {
  final _storage = StorageService();
  final _otpCodeController = TextEditingController();
  final _durationController = TextEditingController(text: '30');

  List<UserModel> _childUsers = [];
  UserModel? _selectedChild;

  List<FreeSpaceRequestModel> _requests = [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _successMessage;
  String? _errorMessage;
  String? _offlineEmergencyPin;
  Timer? _ticker;
  Timer? _cloudSyncTimer;

  // Schedule Free Space (FS1)
  SettingsModel _settings = SettingsModel();
  List<String> _selectedScheduleDays = [];
  bool _isSavingSchedule = false;
  String? _scheduleSuccessMessage;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _startLiveTicker();
    _startCloudSyncPolling();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _cloudSyncTimer?.cancel();
    _otpCodeController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  void _startLiveTicker() {
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _startCloudSyncPolling() {
    _cloudSyncTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _syncCloudRequestsSilently();
    });
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    final users = await _storage.getUsers();
    final children = users.where((u) => u.isAnak).toList();
    final settings = await _storage.getSettings();

    _childUsers = children;
    if (children.isNotEmpty) {
      _selectedChild = children.first;
    }

    _settings = settings;
    _selectedScheduleDays = List<String>.from(settings.scheduleFreeSpaceDays);

    await _loadRequests();
    setState(() => _isLoading = false);
  }

  void _toggleScheduleDay(String day) {
    setState(() {
      if (_selectedScheduleDays.contains(day)) {
        _selectedScheduleDays.remove(day);
      } else {
        _selectedScheduleDays.add(day);
      }
      _scheduleSuccessMessage = null;
    });
  }

  void _selectWeekdaysOnly() {
    setState(() {
      _selectedScheduleDays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
      _scheduleSuccessMessage = null;
    });
  }

  void _clearScheduleDays() {
    setState(() {
      _selectedScheduleDays.clear();
      _scheduleSuccessMessage = null;
    });
  }

  Future<void> _saveScheduleDays() async {
    setState(() {
      _isSavingSchedule = true;
      _scheduleSuccessMessage = null;
    });

    try {
      final updated = _settings.copyWith(scheduleFreeSpaceDays: _selectedScheduleDays);
      await _storage.saveSettings(updated);
      _settings = updated;

      // Broadcast to Child device over cloud sync channel
      await FreeSpaceSyncService.broadcastSettings(updated);

      setState(() {
        _scheduleSuccessMessage = _selectedScheduleDays.isEmpty
            ? 'Jadwal Free Space dinonaktifkan (Kuis aktif setiap hari).'
            : 'Jadwal Free Space (${_selectedScheduleDays.join(', ')}) berhasil disimpan & disinkronkan ke HP Anak!';
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menyimpan jadwal: $e'),
            backgroundColor: AppColors.gradePoor,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingSchedule = false);
    }
  }

  Future<void> _loadRequests() async {
    final localList = await _storage.getFreeSpaceRequests();
    final cloudList = await FreeSpaceSyncService.fetchCloudRequests();

    // Merge lists, newest first, avoiding duplicates by otpCode
    final Map<String, FreeSpaceRequestModel> mergedMap = {};
    for (final r in localList) {
      mergedMap[r.otpCode] = r;
    }
    for (final r in cloudList) {
      // If cloud has newer or approved state, take it
      if (!mergedMap.containsKey(r.otpCode) || r.isApproved || r.isUsed) {
        mergedMap[r.otpCode] = r;
      }
    }

    final mergedList = mergedMap.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    // Persist merged to storage
    await _storage.saveFreeSpaceRequests(mergedList);

    if (mounted) {
      setState(() {
        _requests = mergedList;
      });
    }
  }

  Future<void> _syncCloudRequestsSilently() async {
    try {
      final cloudList = await FreeSpaceSyncService.fetchCloudRequests();
      if (cloudList.isEmpty) return;

      final localList = await _storage.getFreeSpaceRequests();
      final Map<String, FreeSpaceRequestModel> map = {};
      for (final r in localList) {
        map[r.otpCode] = r;
      }
      bool hasChanges = false;
      for (final r in cloudList) {
        if (!map.containsKey(r.otpCode) ||
            map[r.otpCode]!.isApproved != r.isApproved ||
            map[r.otpCode]!.isUsed != r.isUsed) {
          map[r.otpCode] = r;
          hasChanges = true;
        }
      }

      if (hasChanges && mounted) {
        final updatedList = map.values.toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
        await _storage.saveFreeSpaceRequests(updatedList);
        setState(() {
          _requests = updatedList;
        });
      }
    } catch (_) {}
  }

  Future<void> _approveFreeSpace({String? directOtp, int? directDuration}) async {
    final code = directOtp ?? _otpCodeController.text.trim();
    final duration = directDuration ?? int.tryParse(_durationController.text.trim()) ?? 30;

    if (code.isEmpty || code.length != 4) {
      setState(() {
        _errorMessage = 'Masukkan 4 digit kode OTP yang valid!';
        _successMessage = null;
        _offlineEmergencyPin = null;
      });
      return;
    }

    if (duration <= 0) {
      setState(() {
        _errorMessage = 'Durasi bypass harus lebih dari 0 menit!';
        _successMessage = null;
        _offlineEmergencyPin = null;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
      _successMessage = null;
      _offlineEmergencyPin = null;
    });

    try {
      // 1. Reload combined requests
      await _loadRequests();
      final list = await _storage.getFreeSpaceRequests();
      final idx = list.indexWhere((r) => r.otpCode == code);

      FreeSpaceRequestModel targetReq;

      if (idx != -1) {
        final existing = list[idx];
        if (existing.isUsed) {
          setState(() {
            _errorMessage = 'Kode ini sudah pernah digunakan oleh anak.';
          });
          return;
        }
        targetReq = existing.copyWith(
          isApproved: true,
          durationMinutes: duration,
        );
      } else {
        // Code entered directly by parent (e.g. from email, phone call, or verbal)
        // Automatically authorize for the selected child!
        final child = _selectedChild ?? (_childUsers.isNotEmpty ? _childUsers.first : null);
        targetReq = FreeSpaceRequestModel(
          id: 'FS_${DateTime.now().millisecondsSinceEpoch}',
          childId: child?.id ?? 'F0001',
          childUsername: child?.username ?? 'dhirash.sanofela',
          childName: child?.nama ?? 'Dhirash Raiseiya S',
          parentUsername: widget.currentUser.username,
          parentEmail: widget.currentUser.email,
          otpCode: code,
          createdAt: DateTime.now(),
          expiresAt: DateTime.now().add(const Duration(minutes: 5)),
          durationMinutes: duration,
          isApproved: true,
          isUsed: false,
        );
      }

      // 2. Save locally
      await _storage.updateFreeSpaceRequest(targetReq);
      if (idx == -1) {
        await _storage.addFreeSpaceRequest(targetReq);
      }

      // 3. Broadcast approval to cloud sync (instant cross-device delivery to HP Anak)
      await FreeSpaceSyncService.broadcastApproval(
        otpCode: code,
        childUsername: targetReq.childUsername,
        durationMinutes: duration,
        parentUsername: widget.currentUser.username,
      );

      // 4. Generate deterministic offline PIN
      final offlinePin = FreeSpaceSyncService.generateOfflineBypassPin(code, duration);

      setState(() {
        _successMessage =
            'Berhasil mengesahkan Free Space untuk ${targetReq.childName} selama $duration menit!\n'
            'Aplikasi di HP Anak otomatis membuka akses secara real-time.';
        _offlineEmergencyPin = offlinePin;
        _otpCodeController.clear();
      });

      await _loadRequests();
    } catch (e) {
      setState(() {
        _errorMessage = 'Gagal memproses persetujuan: $e';
      });
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  void _promptApproveRequest(FreeSpaceRequestModel req) {
    int selectedDur = int.tryParse(_durationController.text.trim()) ?? 15;
    if (selectedDur <= 0) selectedDur = 15;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              const Icon(Icons.verified_rounded, color: AppColors.accentGreen, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Sah-kan Free Space (${req.otpCode})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pilih durasi waktu bebas bermain untuk ${req.childName}:',
                style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [15, 30, 45, 60].map((dur) {
                  final isSelected = selectedDur == dur;
                  return ChoiceChip(
                    label: Text('$dur Menit'),
                    selected: isSelected,
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    ),
                    onSelected: (sel) {
                      if (sel) {
                        setModalState(() => selectedDur = dur);
                      }
                    },
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal', style: TextStyle(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _durationController.text = '$selectedDur';
                _otpCodeController.text = req.otpCode;
                _approveFreeSpace(directOtp: req.otpCode, directDuration: selectedDur);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentGreen,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: Text('Sah-kan ($selectedDur Menit)'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadRequests,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Info Header Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: AppColors.funHeroGradient,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.3),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.vpn_key_rounded, color: Colors.white, size: 28),
                              SizedBox(width: 12),
                              Text(
                                'Pengesahan Free Space Akses',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Orang tua mengesahkan kode OTP 4 digit yang diminta anak dan menentukan durasi waktu bebas bermain.',
                            style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 1. Jadwal Rutin Free Space (FS1) Card
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.calendar_month_rounded,
                                    color: AppColors.primary, size: 22),
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Jadwal Rutin Free Space (FS1) 📅',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Bebaskan anak dari kuis seharian (00:00 - 23:59)',
                                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Pilih hari di mana perangkat anak dibebaskan penuh dari kuis untuk kegiatan sekolah / belajar daring:',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                          ),
                          const SizedBox(height: 12),

                          // Quick Preset Buttons
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  icon: const Icon(Icons.school_rounded, size: 16),
                                  label: const Text('Senin - Jumat (Sekolah)', style: TextStyle(fontSize: 11)),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primary,
                                    side: const BorderSide(color: AppColors.primary),
                                    padding: const EdgeInsets.symmetric(vertical: 8),
                                  ),
                                  onPressed: _selectWeekdaysOnly,
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                icon: const Icon(Icons.close_rounded, size: 16),
                                label: const Text('Reset', style: TextStyle(fontSize: 11)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.textSecondary,
                                  side: const BorderSide(color: AppColors.border),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                ),
                                onPressed: _clearScheduleDays,
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Weekday Checkboxes / Chips
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: SettingsModel.weekDays.map((day) {
                              final isSelected = _selectedScheduleDays.contains(day);
                              final isToday = day == SettingsModel.getTodayName();

                              return FilterChip(
                                label: Text(
                                  isToday ? '$day (Hari Ini)' : day,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                    color: isSelected ? Colors.white : AppColors.textPrimary,
                                  ),
                                ),
                                selected: isSelected,
                                selectedColor: AppColors.accentGreen,
                                checkmarkColor: Colors.white,
                                backgroundColor: const Color(0xFFF1F5F9),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: isSelected
                                        ? AppColors.accentGreen
                                        : (isToday ? AppColors.primary : AppColors.border),
                                    width: isToday ? 1.5 : 1,
                                  ),
                                ),
                                onSelected: (_) => _toggleScheduleDay(day),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),

                          // Today Status Info
                          if (SettingsModel.isTodayFreeSpace(_selectedScheduleDays))
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.accentGreen.withOpacity(0.4)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.celebration_rounded, color: AppColors.accentGreen, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Hari ini (${SettingsModel.getTodayName()}) BEBAS KUIS aktif! Anak dapat belajar tanpa gangguan popup kuis.',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accentGreen,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          if (_scheduleSuccessMessage != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEFF6FF),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.primary.withOpacity(0.3)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _scheduleSuccessMessage!,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 16),
                          CustomGradientButton(
                            text: 'Simpan Jadwal Free Space (FS1)',
                            icon: Icons.save_rounded,
                            isLoading: _isSavingSchedule,
                            color: AppColors.primary,
                            onPressed: _saveScheduleDays,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Approval Form Card
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Form Pengesahan Kode OTP (FS2) & Durasi Bypass',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Masukkan 4 digit kode yang didapatkan dari anak / email:',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                          const SizedBox(height: 16),

                          if (_successMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.accentGreen.withOpacity(0.3)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.check_circle_rounded,
                                          color: AppColors.accentGreen, size: 20),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          _successMessage!,
                                          style: const TextStyle(
                                            color: AppColors.accentGreen,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (_offlineEmergencyPin != null) ...[
                                    const SizedBox(height: 10),
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                            color: AppColors.accentGreen.withOpacity(0.5)),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            'PIN Pengesahan Darurat (Offline):',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textSecondary),
                                          ),
                                          Text(
                                            _offlineEmergencyPin!,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 2,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.gradePoor.withOpacity(0.3)),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: const TextStyle(
                                  color: AppColors.gradePoor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Child Target Dropdown (Ensures parent can authorize any child explicitly)
                          if (_childUsers.isNotEmpty) ...[
                            const Text(
                              'Pilih Akun Anak:',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary),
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
                                  value: _selectedChild,
                                  isExpanded: true,
                                  items: _childUsers.map((c) {
                                    return DropdownMenuItem<UserModel>(
                                      value: c,
                                      child: Text('${c.nama} (@${c.username})'),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    setState(() => _selectedChild = val);
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],

                          // Kode OTP Input
                          TextField(
                            controller: _otpCodeController,
                            keyboardType: TextInputType.number,
                            maxLength: 4,
                            decoration: const InputDecoration(
                              labelText: 'Kode Rahasia (4 Digit OTP)',
                              hintText: 'Contoh: 4921',
                              prefixIcon: Icon(Icons.pin_rounded, color: AppColors.primary),
                              counterText: '',
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Durasi Bypass Input
                          const Text(
                            'Durasi Tambahan / Waktu Bebas (Menit):',
                            style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 8),

                          Wrap(
                            spacing: 8,
                            children: [15, 30, 45, 60].map((dur) {
                              final isSelected = _durationController.text == '$dur';
                              return ChoiceChip(
                                label: Text('$dur Menit'),
                                selected: isSelected,
                                selectedColor: AppColors.primary,
                                labelStyle: TextStyle(
                                  color: isSelected ? Colors.white : AppColors.textPrimary,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                ),
                                onSelected: (_) {
                                  setState(() => _durationController.text = '$dur');
                                },
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),

                          TextField(
                            controller: _durationController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Atau Masukkan Manual (Menit)',
                              suffixText: 'Menit',
                              prefixIcon: Icon(Icons.alarm_add_rounded, color: AppColors.primary),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Submit Authorization
                          CustomGradientButton(
                            text: 'Sah-kan & Izinkan Free Space',
                            icon: Icons.check_circle_rounded,
                            isLoading: _isSubmitting,
                            color: AppColors.accentGreen,
                            onPressed: _approveFreeSpace,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Request History Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Text(
                              'Riwayat Permintaan Free Space 📋',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Refresh'),
                          onPressed: _loadRequests,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (_requests.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Center(
                          child: Text(
                            'Belum ada permintaan Free Space dari anak.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      ..._requests.map((r) {
                        final isExpired = r.isExpired;
                        final secondsLeft = r.expiresAt.difference(DateTime.now()).inSeconds;

                        Color statusColor;
                        String statusLabel;

                        if (r.isUsed) {
                          statusColor = AppColors.textMuted;
                          statusLabel = 'Sudah Digunakan';
                        } else if (r.isApproved) {
                          statusColor = AppColors.accentGreen;
                          statusLabel = 'Disetujui (${r.durationMinutes ?? 0} Mnt)';
                        } else if (isExpired) {
                          statusColor = AppColors.gradePoor;
                          statusLabel = 'Kadaluarsa (>2 Mnt)';
                        } else {
                          statusColor = AppColors.accentYellow;
                          statusLabel = 'Menunggu (${secondsLeft}s)';
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: statusColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  r.otpCode,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 18,
                                    letterSpacing: 2,
                                    color: statusColor,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${r.childName} (@${r.childUsername})',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Tujuan: @${r.parentUsername}',
                                      style: const TextStyle(
                                          fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: statusColor.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        statusLabel,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!r.isApproved && !r.isUsed)
                                ElevatedButton(
                                  onPressed: () => _promptApproveRequest(r),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.accentGreen,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 10),
                                  ),
                                  child: const Text('Sah-kan 🔑', style: TextStyle(fontSize: 12)),
                                ),
                            ],
                          ),
                        );
                      }).toList(),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}
