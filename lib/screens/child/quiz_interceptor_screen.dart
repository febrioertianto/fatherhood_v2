import 'dart:async';
import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/question_model.dart';
import '../../models/settings_model.dart';
import '../../models/quiz_history_model.dart';
import '../../services/storage_service.dart';
import '../../services/firestore_service.dart';
import '../../services/quiz_service.dart';
import '../../services/mdm_service.dart';
import '../../services/free_space_sync_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/confetti_overlay.dart';
import 'free_space_request_dialog.dart';

class QuizInterceptorScreen extends StatefulWidget {
  final UserModel childUser;
  final Function([int? grantedDurationSeconds]) onQuizPassed;
  final bool isSimulation;

  const QuizInterceptorScreen({
    super.key,
    required this.childUser,
    required this.onQuizPassed,
    this.isSimulation = false,
  });

  @override
  State<QuizInterceptorScreen> createState() => _QuizInterceptorScreenState();
}

class _QuizInterceptorScreenState extends State<QuizInterceptorScreen> {
  final _storage = StorageService();
  final _firestore = FirestoreService();
  List<ShuffledQuestion> _quizQuestions = [];
  int _currentIndex = 0;
  int _correctCount = 0;
  int? _selectedOptionIndex;
  bool _answered = false;
  bool _isLoading = true;

  // Final evaluation state
  bool _quizFinished = false;
  int _finalScore = 0;
  bool _showConfetti = false;

  StreamSubscription? _freeSpaceSub;
  bool _isFreeSpaceDialogOpen = false;
  bool _hasTriggeredPassNavigation = false;

  void _navigateAfterPass(int durationSeconds) {
    if (_hasTriggeredPassNavigation) return;
    _hasTriggeredPassNavigation = true;
    widget.onQuizPassed(durationSeconds);
  }

  @override
  void initState() {
    super.initState();
    if (!widget.isSimulation) {
      MdmService.setQuizActive(true);
      _freeSpaceSub = MdmService.onOpenFreeSpace.listen((_) {
        if (mounted) _openFreeSpaceDialog();
      });
    }
    _startNewQuiz();
  }

  @override
  void dispose() {
    _freeSpaceSub?.cancel();
    if (!widget.isSimulation) {
      MdmService.setQuizActive(false);
    }
    super.dispose();
  }

  Future<void> _startNewQuiz() async {
    setState(() {
      _isLoading = true;
      _quizFinished = false;
      _currentIndex = 0;
      _correctCount = 0;
      _selectedOptionIndex = null;
      _answered = false;
      _showConfetti = false;
    });

    final childAge = widget.childUser.usia ?? 6;
    final parentUid = widget.childUser.idOrtu1;

    List<QuestionModel> allQuestions = [];
    try {
      allQuestions = await _firestore.getQuestionsForChild(
        childAge: childAge,
        parentUid: parentUid,
      );
    } catch (e) {
      debugPrint('[QuizInterceptor] Firestore load fallback to local: $e');
    }

    if (allQuestions.isEmpty) {
      final localQuestions = await _storage.getQuestions();
      allQuestions = localQuestions
          .where((q) => q.isPublic || (parentUid != null && q.createdBy == parentUid))
          .toList();
    }

    final settings = await _storage.getSettings();
    final recentIds = await _storage.getRecentQuestionIds(widget.childUser.username);

    final session = QuizService.generateQuizSession(
      allQuestions: allQuestions,
      settings: settings,
      childAge: childAge,
      excludedQuestionIds: recentIds,
    );

    await _storage.recordQuizSessionQuestionIds(
      widget.childUser.username,
      session.map((q) => q.original.id).toList(),
    );

    setState(() {
      _quizQuestions = session;
      _isLoading = false;
    });
  }

  void _onOptionSelected(int index) {
    if (_answered) return;

    setState(() {
      _selectedOptionIndex = index;
    });
  }

  void _confirmAnswer() {
    if (_answered || _selectedOptionIndex == null) return;

    final current = _quizQuestions[_currentIndex];
    final isCorrect = _selectedOptionIndex == current.correctOptionIndexInShuffled;

    setState(() {
      _answered = true;
      if (isCorrect) {
        _correctCount++;
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex < _quizQuestions.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedOptionIndex = null;
        _answered = false;
      });
    } else {
      _finishQuiz();
    }
  }

  Future<void> _finishQuiz() async {
    final score = QuizService.calculateScore(_correctCount, _quizQuestions.length);
    final isPassed = SettingsModel.isPassed(score);
    final subject = _quizQuestions.isNotEmpty ? _quizQuestions.first.original.subject : 'Pelajaran';

    final historyItem = QuizHistoryModel(
      id: 'QH_${DateTime.now().millisecondsSinceEpoch}',
      childUsername: widget.childUser.username,
      childName: widget.childUser.nama,
      score: score,
      isPassed: isPassed,
      correctCount: _correctCount,
      totalQuestions: _quizQuestions.length,
      subject: subject,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );

    if (widget.isSimulation) {
      // In simulation mode: Do NOT modify device locked state or MDM unlock!
      setState(() {
        _finalScore = score;
        _quizFinished = true;
        _showConfetti = isPassed;
      });
      return;
    }

    // 1. Save last quiz score and store in 10-row history
    await _storage.setLastQuizScore(widget.childUser.username, score);
    await _storage.addQuizScoreHistory(widget.childUser.username, historyItem);

    // 2. Broadcast quiz completion to Parent device (Point 3)
    FreeSpaceSyncService.broadcastQuizCompletion(
      childUsername: widget.childUser.username,
      childName: widget.childUser.nama,
      score: score,
      isPassed: isPassed,
      correctCount: _correctCount,
      totalQuestions: _quizQuestions.length,
      subject: subject,
    );

    setState(() {
      _finalScore = score;
      _quizFinished = true;
      _showConfetti = isPassed;
    });

    if (isPassed) {
      await MdmService.setQuizActive(false);
      // Unlock device and reset countdown
      final settings = await _storage.getSettings();
      final durationSeconds = settings.intervalMinutes * 60;
      await _storage.setRemainingSeconds(
          widget.childUser.username, durationSeconds);
      await _storage.setDeviceLocked(widget.childUser.username, false);
      await MdmService.unlockDevice(durationSeconds);
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          _navigateAfterPass(durationSeconds);
        }
      });
    }
  }

  void _openFreeSpaceDialog() {
    if (_isFreeSpaceDialogOpen) return;
    _isFreeSpaceDialogOpen = true;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => FreeSpaceRequestDialog(
        childUser: widget.childUser,
        onBypassGranted: (durationMinutes) async {
          Navigator.of(context).pop(); // Close dialog
          final durationSeconds = durationMinutes * 60;
          await _storage.setRemainingSeconds(
              widget.childUser.username, durationSeconds);
          await _storage.setDeviceLocked(widget.childUser.username, false);
          await MdmService.unlockDevice(durationSeconds);
          widget.onQuizPassed(durationSeconds); // Bypass screen with exact duration
        },
      ),
    ).then((_) {
      _isFreeSpaceDialogOpen = false;
    });
  }

  Color _getSubjectColor(String subject) {
    switch (subject) {
      case 'Matematika':
        return AppColors.accentYellow;
      case 'Bahasa Inggris':
        return AppColors.accentCyan;
      case 'Pendidikan Kewarganegaraan':
        return AppColors.secondary;
      case 'Bahasa Arab':
        return AppColors.accentGreen;
      case 'Science':
        return AppColors.accentPurple;
      case 'Ilmu Pengetahuan Alam':
        return const Color(0xFF059669);
      default:
        return AppColors.primary;
    }
  }

  IconData _getSubjectIcon(String subject) {
    switch (subject) {
      case 'Matematika':
        return Icons.calculate_rounded;
      case 'Bahasa Inggris':
        return Icons.translate_rounded;
      case 'Pendidikan Kewarganegaraan':
        return Icons.flag_rounded;
      case 'Bahasa Arab':
        return Icons.menu_book_rounded;
      case 'Science':
        return Icons.science_rounded;
      case 'Ilmu Pengetahuan Alam':
        return Icons.eco_rounded;
      default:
        return Icons.school_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 16),
              Text(
                'Menyiapkan Quiz Cerdas untukmu...',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
              ),
            ],
          ),
        ),
      );
    }

    if (_quizQuestions.isEmpty) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.help_outline, size: 60, color: AppColors.textMuted),
              const SizedBox(height: 16),
              const Text('Belum ada soal untuk mata pelajaran ini.'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _startNewQuiz,
                child: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    return ConfettiCelebration(
      isPlaying: _showConfetti,
      child: WillPopScope(
        onWillPop: () async => widget.isSimulation, // In simulation mode, user can exit cleanly!
        child: Scaffold(
          backgroundColor: const Color(0xFFF1F5F9),
          body: SafeArea(
            child: _quizFinished ? _buildResultView() : _buildQuizQuestionView(),
          ),
        ),
      ),
    );
  }

  Widget _buildQuizQuestionView() {
    final currentShuffled = _quizQuestions[_currentIndex];
    final question = currentShuffled.original;
    final subjectColor = _getSubjectColor(question.subject);
    final subjectIcon = _getSubjectIcon(question.subject);
    final progress = (_currentIndex + 1) / _quizQuestions.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Interception Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              gradient: widget.isSimulation
                  ? const LinearGradient(
                      colors: [Color(0xFFD97706), Color(0xFFB45309)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: (widget.isSimulation ? const Color(0xFFD97706) : AppColors.primary).withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  widget.isSimulation ? Icons.science_rounded : Icons.security_rounded,
                  color: Colors.white,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.isSimulation
                            ? 'Simulasi Kuis • Mode Pengujian'
                            : 'Fatherhood MDM • Waktunya Belajar!',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        widget.isSimulation
                            ? 'Latihan kuis bebas tanpa mengunci device'
                            : 'Selesaikan quiz untuk melanjutkan bermain gadget',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.isSimulation)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
                    tooltip: 'Tutup Simulasi',
                    onPressed: () => Navigator.of(context).pop(),
                  )
                else
                  TextButton(
                    onPressed: _openFreeSpaceDialog,
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.2),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      'Free Space',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Progress indicator & Counter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: subjectColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: subjectColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(subjectIcon, size: 16, color: subjectColor),
                    const SizedBox(width: 6),
                    Text(
                      question.subject,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: subjectColor,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Soal ${_currentIndex + 1} dari ${_quizQuestions.length}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Progress bar
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(subjectColor),
              minHeight: 8,
            ),
          ),
          const SizedBox(height: 20),

          // Question Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('❓', style: TextStyle(fontSize: 20)),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        question.questionText,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                if (question.iconName != null && question.iconName!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          subjectColor.withOpacity(0.12),
                          const Color(0xFFF8FAFC),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: subjectColor.withOpacity(0.25), width: 1.5),
                    ),
                    child: Center(
                      child: Text(
                        question.iconName!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 44, letterSpacing: 4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Options List
          ...List.generate(currentShuffled.shuffledOptions.length, (index) {
            final optionText = currentShuffled.shuffledOptions[index];
            final optionLetters = ['A', 'B', 'C', 'D'];
            final letter = index < optionLetters.length ? optionLetters[index] : '${index + 1}';

            Color tileBg = Colors.white;
            Color tileBorder = AppColors.border;
            Color letterBg = AppColors.primaryLight;
            Color letterColor = AppColors.primary;
            Widget? statusIcon;

            if (_answered) {
              if (index == currentShuffled.correctOptionIndexInShuffled) {
                // Correct answer
                tileBg = const Color(0xFFECFDF5);
                tileBorder = AppColors.accentGreen;
                letterBg = AppColors.accentGreen;
                letterColor = Colors.white;
                statusIcon = const Icon(Icons.check_circle_rounded,
                    color: AppColors.accentGreen, size: 24);
              } else if (index == _selectedOptionIndex) {
                // Selected incorrect
                tileBg = const Color(0xFFFEF2F2);
                tileBorder = AppColors.gradePoor;
                letterBg = AppColors.gradePoor;
                letterColor = Colors.white;
                statusIcon = const Icon(Icons.cancel_rounded,
                    color: AppColors.gradePoor, size: 24);
              }
            } else if (index == _selectedOptionIndex) {
              // Selected by child, awaiting confirmation!
              tileBg = const Color(0xFFEEF2FF);
              tileBorder = AppColors.primary;
              letterBg = AppColors.primary;
              letterColor = Colors.white;
              statusIcon = const Icon(Icons.radio_button_checked_rounded,
                  color: AppColors.primary, size: 22);
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  color: tileBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: tileBorder, width: index == _selectedOptionIndex || (_answered && index == currentShuffled.correctOptionIndexInShuffled) ? 2 : 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.02),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => _onOptionSelected(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: letterBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: Text(
                                letter,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: letterColor,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              optionText,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: _answered && index == currentShuffled.correctOptionIndexInShuffled
                                    ? AppColors.accentGreen
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (statusIcon != null) statusIcon,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),

          // Educational Trivia Box ("Tahukah Kamu?")
          if (_answered && question.explanation != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.accentYellow.withOpacity(0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('💡', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      question.explanation!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // Action Buttons: Konfirmasi Jawaban or Pertanyaan Selanjutnya
          if (!_answered) ...[
            CustomGradientButton(
              text: 'Konfirmasi Jawaban 🔒',
              icon: Icons.check_circle_rounded,
              color: _selectedOptionIndex != null ? AppColors.primary : const Color(0xFF94A3B8),
              onPressed: _selectedOptionIndex != null ? _confirmAnswer : null,
            ),
            if (_selectedOptionIndex == null) ...[
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'Pilih salah satu jawaban di atas untuk mengonfirmasi',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ] else ...[
            CustomGradientButton(
              text: _currentIndex < _quizQuestions.length - 1
                  ? 'Pertanyaan Selanjutnya ➔'
                  : 'Lihat Nilai Akhir ⭐',
              icon: _currentIndex < _quizQuestions.length - 1
                  ? Icons.arrow_forward_rounded
                  : Icons.star_rounded,
              color: AppColors.accentGreen,
              onPressed: _nextQuestion,
            ),
          ],

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildResultView() {
    final isPassed = SettingsModel.isPassed(_finalScore);
    final evalMessage = SettingsModel.getEvaluationMessage(_finalScore);

    Color headerColor;
    IconData headerIcon;
    String feedbackSubtitle;

    if (_finalScore >= 80) {
      headerColor = AppColors.accentGreen;
      headerIcon = Icons.stars_rounded;
      feedbackSubtitle = 'Selamat! Nilaimu sangat membanggakan. Kamu boleh lanjut bermain di gadget.';
    } else if (_finalScore >= 61) {
      headerColor = AppColors.accentYellow;
      headerIcon = Icons.sentiment_satisfied_alt_rounded;
      feedbackSubtitle = 'Ayo coba sekali lagi dengan lebih teliti ya, sedikit lagi nilaimu mencapai 80!';
    } else {
      headerColor = AppColors.gradePoor;
      headerIcon = Icons.refresh_rounded;
      feedbackSubtitle = 'Jangan menyerah! Ulangi sesi quiz baru untuk mengasah pemahamanmu.';
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.border, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: headerColor.withOpacity(0.18),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Icon Badge
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  color: headerColor.withOpacity(0.12),
                  shape: BoxShape.circle,
                  border: Border.all(color: headerColor.withOpacity(0.3), width: 3),
                ),
                child: Icon(headerIcon, color: headerColor, size: 52),
              ),
              const SizedBox(height: 20),

              // Score Display (10 - 100)
              Text(
                '$_finalScore',
                style: TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w900,
                  color: headerColor,
                  letterSpacing: -1,
                ),
              ),
              const Text(
                'Skala Nilai 10 - 100',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),

              // Title
              Text(
                evalMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: headerColor,
                ),
              ),
              const SizedBox(height: 8),

              // Subtitle
              Text(
                feedbackSubtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),

              // Score Breakdown Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem('Jawaban Benar', '$_correctCount', AppColors.accentGreen),
                    Container(height: 30, width: 1, color: AppColors.border),
                    _buildStatItem('Total Soal', '${_quizQuestions.length}', AppColors.textPrimary),
                    Container(height: 30, width: 1, color: AppColors.border),
                    _buildStatItem('Batas Lulus', '80', AppColors.primary),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              // Action Buttons
              if (widget.isSimulation) ...[
                CustomGradientButton(
                  text: isPassed ? 'Selesai Simulasi 🎉' : 'Ulangi Soal Baru 🔄',
                  icon: isPassed ? Icons.check_circle_rounded : Icons.replay_rounded,
                  color: isPassed ? AppColors.accentGreen : headerColor,
                  onPressed: () {
                    if (isPassed) {
                      Navigator.of(context).pop();
                    } else {
                      _startNewQuiz();
                    }
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Tutup Simulasi'),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ] else if (isPassed) ...[
                CustomGradientButton(
                  text: 'Lanjutkan Bermain Gadget 🎮',
                  icon: Icons.check_circle_rounded,
                  color: AppColors.accentGreen,
                  onPressed: () async {
                    final settings = await _storage.getSettings();
                    final durationSeconds = settings.intervalMinutes * 60;
                    _navigateAfterPass(durationSeconds);
                  },
                ),
              ] else ...[
                CustomGradientButton(
                  text: 'Ulangi Quiz Baru 🔄',
                  icon: Icons.replay_rounded,
                  color: headerColor,
                  onPressed: _startNewQuiz,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.key_rounded, size: 18),
                  label: const Text('Minta Kode Free Space Ayah/Bunda'),
                  onPressed: _openFreeSpaceDialog,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
