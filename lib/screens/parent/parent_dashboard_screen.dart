import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/free_space_model.dart';
import '../../models/quiz_history_model.dart';
import '../../services/storage_service.dart';
import '../../services/mdm_service.dart';
import '../../services/free_space_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/stat_card.dart';
import '../common/quiz_score_history_dialog.dart';

class ParentDashboardScreen extends StatefulWidget {
  final UserModel user;
  final Function(int tabIndex) onNavigateToTab;

  const ParentDashboardScreen({
    super.key,
    required this.user,
    required this.onNavigateToTab,
  });

  @override
  State<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends State<ParentDashboardScreen> {
  final _storage = StorageService();
  List<UserModel> _kids = [];
  Map<String, int> _remainingSecondsMap = {};
  Map<String, int?> _lastScoresMap = {};
  List<FreeSpaceRequestModel> _pendingFreeSpaceRequests = [];
  int _totalQuestions = 0;
  bool _isLoading = true;
  Timer? _cloudSyncTimer;
  int _lastProcessedQuizTimestamp = DateTime.now().millisecondsSinceEpoch - (15 * 60 * 1000);
  Map<String, dynamic>? _latestQuizCompletionNotification;

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
    _startSyncPolling();
  }

  @override
  void dispose() {
    _cloudSyncTimer?.cancel();
    super.dispose();
  }

  void _startSyncPolling() {
    _cloudSyncTimer?.cancel();
    _cloudSyncTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      try {
        final completions = await FreeSpaceSyncService.fetchQuizCompletions(sinceMinutes: 10);
        if (completions.isNotEmpty && mounted) {
          // Sort newest timestamp first
          completions.sort((a, b) => ((b['timestamp'] as num?)?.toInt() ?? 0)
              .compareTo(((a['timestamp'] as num?)?.toInt() ?? 0)));
          final latest = completions.first;
          final ts = (latest['timestamp'] as num?)?.toInt() ?? 0;
          if (ts > _lastProcessedQuizTimestamp) {
            _lastProcessedQuizTimestamp = ts;
            final childUser = latest['childUsername']?.toString() ?? '';
            final childName = latest['childName']?.toString() ?? 'Anak';
            final score = (latest['score'] as num?)?.toInt() ?? 0;
            final isPassed = latest['isPassed'] == true;
            final correct = (latest['correctCount'] as num?)?.toInt() ?? 0;
            final total = (latest['totalQuestions'] as num?)?.toInt() ?? 5;
            final subject = latest['subject']?.toString() ?? 'Umum';

            // Persist to local score history
            final historyItem = QuizHistoryModel(
              id: 'QH_${ts}_$childUser',
              childUsername: childUser,
              childName: childName,
              score: score,
              isPassed: isPassed,
              correctCount: correct,
              totalQuestions: total,
              subject: subject,
              timestamp: ts,
            );
            await _storage.addQuizScoreHistory(childUser, historyItem);
            await _storage.setLastQuizScore(childUser, score);

            if (!mounted) return;
            setState(() {
              _lastScoresMap[childUser] = score;
              _latestQuizCompletionNotification = latest;
            });
            _loadDashboardData();
            _showQuizCompletionNotification(latest);
          }
        }
      } catch (_) {}
    });
  }

  void _showQuizCompletionNotification(Map<String, dynamic> data) {
    final childName = data['childName'] ?? 'Anak';
    final score = (data['score'] as num?)?.toInt() ?? 0;
    final isPassed = data['isPassed'] == true;
    final subject = data['subject'] ?? 'Pelajaran';
    final childUsername = data['childUsername'] ?? '';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isPassed ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isPassed ? Icons.celebration_rounded : Icons.info_outline_rounded,
                color: isPassed ? AppColors.accentGreen : AppColors.accentYellow,
                size: 26,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Kuis Anak Selesai! 🔔',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$childName baru saja menyelesaikan sesi kuis $subject.',
              style: const TextStyle(fontSize: 14, color: AppColors.textPrimary, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isPassed ? const Color(0xFFECFDF5) : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isPassed ? AppColors.accentGreen.withOpacity(0.4) : AppColors.gradePoor.withOpacity(0.4),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Nilai Akhir', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      Text(
                        '$score / 100',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: isPassed ? AppColors.accentGreen : AppColors.gradePoor,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isPassed ? AppColors.accentGreen : AppColors.gradePoor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isPassed ? 'LULUS 🎉' : 'REMEDIAL 🔄',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isPassed
                  ? 'Anak telah lulus kuis dan waktu bermain gadget kembali dibuka secara otomatis.'
                  : 'Anak belum mencapai ambang batas nilai 80 dan perlu mengulang kuis.',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.3),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.history_rounded, size: 16),
            label: const Text('Lihat Riwayat'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              QuizScoreHistoryDialog.show(
                context,
                childUsername: childUsername,
                childName: childName,
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _loadDashboardData() async {
    setState(() => _isLoading = true);

    final allUsers = await _storage.getUsers();
    final questions = await _storage.getQuestions();
    final requests = await _storage.getFreeSpaceRequests();

    final kids = allUsers.where((u) => u.isAnak).toList();
    final remainingMap = <String, int>{};
    final scoresMap = <String, int?>{};

    for (final k in kids) {
      remainingMap[k.username] = await _storage.getRemainingSeconds(k.username);
      scoresMap[k.username] = await _storage.getLastQuizScore(k.username);
    }

    // Filter pending free space requests for this parent
    final pending = requests.where((r) => !r.isApproved && !r.isExpired && !r.isUsed).toList();

    setState(() {
      _kids = kids;
      _totalQuestions = questions.length;
      _remainingSecondsMap = remainingMap;
      _lastScoresMap = scoresMap;
      _pendingFreeSpaceRequests = pending;
      _isLoading = false;
    });
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m}m ${s}s';
  }

  Future<void> _adjustChildPlaytime(UserModel kid, int newSeconds) async {
    final clampedSecs = max(0, newSeconds);
    final isLocked = clampedSecs <= 0;

    // 1. Update local storage
    await _storage.setRemainingSeconds(kid.username, clampedSecs);
    await _storage.setDeviceLocked(kid.username, isLocked);

    // If MDM running locally (e.g. parent and child same phone/simulation)
    if (isLocked) {
      await MdmService.lockDeviceNow();
    } else {
      await MdmService.unlockDevice(clampedSecs);
    }

    // 2. Broadcast to child's device over cloud channel
    if (isLocked) {
      await FreeSpaceSyncService.broadcastDirectLock(
        childUsername: kid.username,
        parentUsername: widget.user.username,
      );
    } else {
      await FreeSpaceSyncService.broadcastTimeAdjustment(
        childUsername: kid.username,
        remainingSeconds: clampedSecs,
        parentUsername: widget.user.username,
      );
    }

    await _loadDashboardData();

    if (!mounted) return;
    final mins = (clampedSecs / 60).round();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isLocked
              ? 'Waktu bermain ${kid.nama} diakhiri & kuis langsung dipush ke HP Anak! 🔒'
              : 'Sisa waktu bermain ${kid.nama} disetel ke $mins menit & disinkronkan real-time! ⏱️',
        ),
        backgroundColor: isLocked ? AppColors.gradePoor : AppColors.accentGreen,
      ),
    );
  }

  void _showSetTimeDialog(UserModel kid, int currentRemaining) {
    int selectedMinutes = (currentRemaining / 60).ceil();
    if (selectedMinutes <= 0) selectedMinutes = 15;
    final customController = TextEditingController(text: '$selectedMinutes');

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
          title: Row(
            children: [
              const Icon(Icons.timer_rounded, color: AppColors.primary, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Atur Sisa Waktu ${kid.nama}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ubah langsung sisa waktu bermain anak. Pengurangan atau penambahan ini akan langsung tersinkron ke HP Anak secara realtime:',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Pilihan Cepat:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [5, 10, 15, 20, 30, 45, 60].map((mins) {
                    final isSel = selectedMinutes == mins;
                    return ChoiceChip(
                      label: Text('$mins Mnt'),
                      selected: isSel,
                      selectedColor: AppColors.primary,
                      labelStyle: TextStyle(
                        color: isSel ? Colors.white : AppColors.textPrimary,
                        fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                        fontSize: 12,
                      ),
                      onSelected: (sel) {
                        if (sel) {
                          setModalState(() {
                            selectedMinutes = mins;
                            customController.text = '$mins';
                          });
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: customController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Atur Menit Manual',
                    hintText: 'Misal: 10 atau 25',
                    prefixIcon: Icon(Icons.edit_calendar_rounded, color: AppColors.primary),
                    suffixText: 'Menit',
                  ),
                  onChanged: (val) {
                    final parsed = int.tryParse(val);
                    if (parsed != null && parsed >= 0) {
                      setModalState(() => selectedMinutes = parsed);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal', style: TextStyle(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                final mins = int.tryParse(customController.text.trim()) ?? selectedMinutes;
                _adjustChildPlaytime(kid, mins * 60);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: const Text('Terapkan Sekarang 🚀'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    return RefreshIndicator(
      onRefresh: _loadDashboardData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Welcome Card
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: Colors.white,
                    child: Text(
                      widget.user.nama.startsWith('F_E_W') ? '👨' : '👩',
                      style: const TextStyle(fontSize: 32),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Halo, ${widget.user.nama}! 👋',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Monitoring & Edukasi Screen Time Anak',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Latest Quiz Completion Banner if any
            if (_latestQuizCompletionNotification != null) ...[
              Container(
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
                      color: AppColors.accentGreen.withOpacity(0.12),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.celebration_rounded, color: AppColors.accentGreen, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🔔 ${_latestQuizCompletionNotification!['childName']} Selesai Kuis!',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                              color: Color(0xFF065F46),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Materi: ${_latestQuizCompletionNotification!['subject']} • Nilai: ${_latestQuizCompletionNotification!['score']}/100 ${_latestQuizCompletionNotification!['isPassed'] == true ? '(LULUS 🎉)' : '(REMEDIAL 🔄)'}',
                            style: const TextStyle(fontSize: 12, color: Color(0xFF047857), fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final kidUser = _latestQuizCompletionNotification!['childUsername'] ?? '';
                        final kidName = _latestQuizCompletionNotification!['childName'] ?? 'Anak';
                        QuizScoreHistoryDialog.show(
                          context,
                          childUsername: kidUser,
                          childName: kidName,
                        );
                      },
                      child: const Text('Riwayat', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF065F46))),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18, color: Color(0xFF065F46)),
                      onPressed: () => setState(() => _latestQuizCompletionNotification = null),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Pending Free Space Notification Banner if any
            if (_pendingFreeSpaceRequests.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.accentYellow, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.notifications_active_rounded,
                            color: Color(0xFFB45309), size: 24),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Ada ${_pendingFreeSpaceRequests.length} Permintaan Free Space!',
                            style: const TextStyle(
                              color: Color(0xFF92400E),
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._pendingFreeSpaceRequests.map((req) {
                      final secsLeft = req.expiresAt.difference(DateTime.now()).inSeconds;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '👦 ${req.childName} • Kode: ${req.otpCode} (${secsLeft > 0 ? '$secsLeft dtk' : 'kadaluarsa'})',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF78350F),
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () => widget.onNavigateToTab(4), // Go to Free Space tab
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text('Sah-kan', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Stat Cards Row
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    title: 'Anak Terpantau',
                    value: '${_kids.length}',
                    subtitle: 'Akun Aktif',
                    icon: Icons.child_care_rounded,
                    iconColor: AppColors.secondary,
                    onTap: () => widget.onNavigateToTab(1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    title: 'Bank Soal Quiz',
                    value: '$_totalQuestions',
                    subtitle: '6 Pelajaran',
                    icon: Icons.quiz_rounded,
                    iconColor: AppColors.accentGreen,
                    onTap: () => widget.onNavigateToTab(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Kids Device Monitoring Section
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Monitoring Device Anak 📱',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Refresh'),
                  onPressed: _loadDashboardData,
                ),
              ],
            ),
            const SizedBox(height: 8),

            ..._kids.map((kid) {
              final remaining = _remainingSecondsMap[kid.username] ?? 0;
              final lastScore = _lastScoresMap[kid.username];
              final isLocked = remaining <= 0;

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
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
                        CircleAvatar(
                          backgroundColor: kid.usia == 6
                              ? AppColors.accentYellow.withOpacity(0.2)
                              : AppColors.accentCyan.withOpacity(0.2),
                          child: Text(kid.usia == 6 ? '👦' : '🧒', style: const TextStyle(fontSize: 20)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                kid.nama,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Usia: ${kid.usia ?? '-'} Tahun • @${kid.username}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isLocked ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isLocked ? AppColors.gradePoor.withOpacity(0.3) : AppColors.accentGreen.withOpacity(0.3),
                            ),
                          ),
                          child: Text(
                            isLocked ? 'Quiz Intercepted 🔒' : 'Device Active 🟢',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isLocked ? AppColors.gradePoor : AppColors.accentGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Screen Time Tersisa',
                              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatTime(remaining),
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: isLocked ? AppColors.gradePoor : AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () {
                            QuizScoreHistoryDialog.show(
                              context,
                              childUsername: kid.username,
                              childName: kid.nama,
                            );
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Nilai Terakhir',
                                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                                    ),
                                    SizedBox(width: 4),
                                    Icon(Icons.history_rounded, size: 12, color: AppColors.primary),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      lastScore != null ? '$lastScore / 100' : 'Belum Ada',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: (lastScore ?? 0) >= 80
                                            ? AppColors.accentGreen
                                            : AppColors.accentYellow,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textMuted),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Kelola Waktu Bermain Anak (Push Realtime) ⏱️:',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: remaining >= 600
                              ? () => _adjustChildPlaytime(kid, remaining - (10 * 60))
                              : () => _adjustChildPlaytime(kid, 0),
                          icon: const Icon(Icons.remove_circle_outline_rounded, size: 14),
                          label: const Text('-10 Mnt', style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.gradePoor,
                            side: const BorderSide(color: AppColors.gradePoor),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _adjustChildPlaytime(kid, remaining + (15 * 60)),
                          icon: const Icon(Icons.add_circle_outline_rounded, size: 14),
                          label: const Text('+15 Mnt', style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.accentGreen,
                            side: const BorderSide(color: AppColors.accentGreen),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _showSetTimeDialog(kid, remaining),
                          icon: const Icon(Icons.tune_rounded, size: 14),
                          label: const Text('Atur Waktu ⚙️', style: TextStyle(fontSize: 11)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _adjustChildPlaytime(kid, 0),
                          icon: const Icon(Icons.lock_clock_rounded, size: 14),
                          label: const Text('Kunci Kuis Sekarang 🔒', style: TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.gradePoor,
                            side: BorderSide(color: AppColors.gradePoor.withOpacity(0.5)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),

            const SizedBox(height: 16),

            // Quick Nav Cards
            const Text(
              'Akses Cepat Pengaturan ⚙️',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildQuickActionCard(
                    title: 'Atur Pelajaran',
                    subtitle: 'Set Up Quiz',
                    icon: Icons.tune_rounded,
                    color: AppColors.primary,
                    onTap: () => widget.onNavigateToTab(3),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildQuickActionCard(
                    title: 'Tambah Soal',
                    subtitle: 'Master Soal',
                    icon: Icons.add_circle_outline_rounded,
                    color: AppColors.accentPurple,
                    onTap: () => widget.onNavigateToTab(2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
