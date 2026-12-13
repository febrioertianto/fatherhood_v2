import 'package:flutter/material.dart';
import '../../models/user_model.dart';
import '../../models/question_model.dart';
import '../../models/settings_model.dart';
import '../../services/storage_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';

class MasterQuestionScreen extends StatefulWidget {
  final UserModel currentUser;

  const MasterQuestionScreen({super.key, required this.currentUser});

  @override
  State<MasterQuestionScreen> createState() => _MasterQuestionScreenState();
}

class _MasterQuestionScreenState extends State<MasterQuestionScreen> {
  final _storage = StorageService();
  final _firestore = FirestoreService();
  List<QuestionModel> _questions = [];
  String _selectedSubjectFilter = 'Semua';
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadQuestions();
  }

  Future<void> _loadQuestions() async {
    setState(() => _isLoading = true);
    final localQuestions = await _storage.getQuestions();
    List<QuestionModel> list = localQuestions;

    try {
      final defaultPublic = localQuestions
          .where((q) => q.createdBy.toUpperCase() == 'SYSTEM')
          .toList();
      if (defaultPublic.isNotEmpty) {
        await _firestore.seedPublicQuestionsIfEmpty(defaultPublic);
      }
      final remoteList =
          await _firestore.getQuestionsForParent(widget.currentUser.id);
      if (remoteList.isNotEmpty) {
        list = remoteList;
        await _storage.saveQuestions(remoteList);
      }
    } catch (e) {
      debugPrint('[MasterQuestion] Firestore load fallback to local: $e');
    }

    if (!mounted) return;
    setState(() {
      _questions = list;
      _isLoading = false;
    });
  }

  List<QuestionModel> get _filteredQuestions {
    return _questions.where((q) {
      bool subjectMatch;
      if (_selectedSubjectFilter == 'Semua') {
        subjectMatch = true;
      } else if (_selectedSubjectFilter == '⭐ Buatan Ortu') {
        subjectMatch = q.createdBy.isNotEmpty &&
            q.createdBy != 'SYSTEM' &&
            q.createdBy != 'System';
      } else {
        subjectMatch = q.subject == _selectedSubjectFilter;
      }
      final queryMatch = _searchQuery.isEmpty ||
          q.questionText.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          q.subject.toLowerCase().contains(_searchQuery.toLowerCase());
      return subjectMatch && queryMatch;
    }).toList();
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

  void _showAddEditQuestionDialog([QuestionModel? questionToEdit]) {
    final isEditing = questionToEdit != null;
    final questionTextController =
        TextEditingController(text: questionToEdit?.questionText ?? '');
    final optAController =
        TextEditingController(text: questionToEdit?.options.isNotEmpty == true ? questionToEdit!.options[0] : '');
    final optBController =
        TextEditingController(text: (questionToEdit?.options.length ?? 0) > 1 ? questionToEdit!.options[1] : '');
    final optCController =
        TextEditingController(text: (questionToEdit?.options.length ?? 0) > 2 ? questionToEdit!.options[2] : '');
    final optDController =
        TextEditingController(text: (questionToEdit?.options.length ?? 0) > 3 ? questionToEdit!.options[3] : '');
    final explanationController =
        TextEditingController(text: questionToEdit?.explanation ?? '');
    final ageMinController =
        TextEditingController(text: questionToEdit?.targetAgeMin.toString() ?? '6');
    final ageMaxController =
        TextEditingController(text: questionToEdit?.targetAgeMax.toString() ?? '8');

    String selectedSubject = questionToEdit?.subject ?? SettingsModel.allSubjects.first;
    int selectedCorrectIndex = questionToEdit?.correctIndex ?? 0;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24,
                right: 24,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEditing ? 'Edit Soal Quiz' : 'Tambah Soal Baru',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(),
                    const SizedBox(height: 8),

                    // Subject Dropdown
                    const Text('Mata Pelajaran:', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                        color: AppColors.background,
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: selectedSubject,
                          isExpanded: true,
                          items: SettingsModel.allSubjects.map((s) {
                            return DropdownMenuItem(value: s, child: Text(s));
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) setModalState(() => selectedSubject = val);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Target Age Range
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: ageMinController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Target Usia Min (Thn)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: ageMaxController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Target Usia Max (Thn)'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Question Text
                    TextField(
                      controller: questionTextController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Isi Pertanyaan Soal',
                        hintText: 'Tuliskan pertanyaan yang menarik untuk anak...',
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Options A, B, C, D
                    const Text('Pilihan Jawaban (Pilih radio untuk kunci jawaban yang benar):',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    const SizedBox(height: 8),

                    _buildOptionInput(
                      label: 'Opsi A',
                      controller: optAController,
                      isSelected: selectedCorrectIndex == 0,
                      onRadioSelect: () => setModalState(() => selectedCorrectIndex = 0),
                    ),
                    const SizedBox(height: 8),
                    _buildOptionInput(
                      label: 'Opsi B',
                      controller: optBController,
                      isSelected: selectedCorrectIndex == 1,
                      onRadioSelect: () => setModalState(() => selectedCorrectIndex = 1),
                    ),
                    const SizedBox(height: 8),
                    _buildOptionInput(
                      label: 'Opsi C',
                      controller: optCController,
                      isSelected: selectedCorrectIndex == 2,
                      onRadioSelect: () => setModalState(() => selectedCorrectIndex = 2),
                    ),
                    const SizedBox(height: 8),
                    _buildOptionInput(
                      label: 'Opsi D',
                      controller: optDController,
                      isSelected: selectedCorrectIndex == 3,
                      onRadioSelect: () => setModalState(() => selectedCorrectIndex = 3),
                    ),
                    const SizedBox(height: 14),

                    // Explanation ("Tahukah Kamu?")
                    TextField(
                      controller: explanationController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Tahukah Kamu? (Edukasi Tambahan)',
                        hintText: 'Fakta menarik atau penjelasan konsep jawaban...',
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Save Button
                    CustomGradientButton(
                      text: isEditing ? 'Simpan Perubahan Soal' : 'Simpan Soal ke Bank Data',
                      icon: Icons.check_circle_rounded,
                      onPressed: () async {
                        final qText = questionTextController.text.trim();
                        final optA = optAController.text.trim();
                        final optB = optBController.text.trim();
                        final optC = optCController.text.trim();
                        final optD = optDController.text.trim();

                        if (qText.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('⚠️ Isi pertanyaan soal tidak boleh kosong!'),
                              backgroundColor: AppColors.gradePoor,
                            ),
                          );
                          return;
                        }

                        if (optA.isEmpty || optB.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('⚠️ Minimal Opsi A dan Opsi B harus diisi!'),
                              backgroundColor: AppColors.gradePoor,
                            ),
                          );
                          return;
                        }

                        final options = [optA, optB];
                        if (optC.isNotEmpty) options.add(optC);
                        if (optD.isNotEmpty) options.add(optD);

                        int safeCorrectIndex = selectedCorrectIndex;
                        if (safeCorrectIndex >= options.length) {
                          safeCorrectIndex = 0;
                        }

                        final newQuestion = QuestionModel(
                          id: questionToEdit?.id ?? 'Q_${DateTime.now().millisecondsSinceEpoch}',
                          subject: selectedSubject,
                          targetAgeMin: int.tryParse(ageMinController.text.trim()) ?? 6,
                          targetAgeMax: int.tryParse(ageMaxController.text.trim()) ?? 8,
                          questionText: qText,
                          options: options,
                          correctIndex: safeCorrectIndex,
                          explanation: explanationController.text.trim(),
                          createdBy: isEditing ? questionToEdit.createdBy : widget.currentUser.id,
                          visibility: isEditing ? questionToEdit.visibility : 'private',
                        );

                        try {
                          if (isEditing) {
                            await _firestore.updateQuestion(newQuestion);
                          } else {
                            await _firestore.addQuestion(newQuestion);
                          }
                        } catch (e) {
                          debugPrint('[MasterQuestion] Firestore save error: $e');
                        }

                        if (isEditing) {
                          await _storage.updateQuestion(newQuestion);
                        } else {
                          await _storage.addQuestion(newQuestion);
                        }

                        if (!mounted) return;
                        Navigator.pop(ctx);

                        // Reset filter & search to 'Semua' so the newly created question is immediately visible at the top!
                        setState(() {
                          _selectedSubjectFilter = 'Semua';
                          _searchQuery = '';
                        });
                        await _loadQuestions();

                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isEditing
                                ? '✅ Soal berhasil diperbarui!'
                                : '✅ Soal baru berhasil disimpan & langsung tampil di urutan teratas! 📝'),
                            backgroundColor: AppColors.accentGreen,
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 3),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOptionInput({
    required String label,
    required TextEditingController controller,
    required bool isSelected,
    required VoidCallback onRadioSelect,
  }) {
    return Row(
      children: [
        Radio<bool>(
          value: true,
          groupValue: isSelected,
          activeColor: AppColors.accentGreen,
          onChanged: (_) => onRadioSelect(),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              labelText: label,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              suffixIcon: isSelected
                  ? const Icon(Icons.check_circle, color: AppColors.accentGreen)
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  void _deleteQuestionConfirm(QuestionModel q) {
    if (q.isPublic && q.createdBy != widget.currentUser.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Soal default publik tidak dapat dihapus.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Soal?'),
        content: Text('Apakah Anda yakin ingin menghapus soal ini: "${q.questionText}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.gradePoor),
            onPressed: () async {
              try {
                await _firestore.deleteQuestion(q.id);
              } catch (e) {
                debugPrint('[MasterQuestion] Firestore delete error: $e');
              }
              await _storage.deleteQuestion(q.id);
              if (!mounted) return;
              Navigator.pop(ctx);
              _loadQuestions();
            },
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filterOptions = ['Semua', '⭐ Buatan Ortu', ...SettingsModel.allSubjects];

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddEditQuestionDialog(),
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('Tambah Soal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Column(
              children: [
                // Search and Filters Header
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    children: [
                      // Search field
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Cari pertanyaan atau materi...',
                          prefixIcon: const Icon(Icons.search_rounded, color: AppColors.primary),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, size: 18),
                                  onPressed: () => setState(() => _searchQuery = ''),
                                )
                              : null,
                        ),
                        onChanged: (val) => setState(() => _searchQuery = val),
                      ),
                      const SizedBox(height: 10),

                      // Horizontal Subject Filter Chips
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: filterOptions.map((subj) {
                            final isSelected = _selectedSubjectFilter == subj;
                            final color = subj == 'Semua'
                                ? AppColors.primary
                                : (subj == '⭐ Buatan Ortu'
                                    ? const Color(0xFFD97706)
                                    : _getSubjectColor(subj));

                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(subj),
                                selected: isSelected,
                                selectedColor: color.withOpacity(0.18),
                                labelStyle: TextStyle(
                                  color: isSelected ? color : AppColors.textSecondary,
                                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                                  fontSize: 12,
                                ),
                                onSelected: (val) {
                                  if (val) setState(() => _selectedSubjectFilter = subj);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),

                // Question Cards List
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    itemCount: _filteredQuestions.length,
                    itemBuilder: (context, index) {
                      final q = _filteredQuestions[index];
                      final color = _getSubjectColor(q.subject);
                      final isParentCustom = q.createdBy.isNotEmpty &&
                          q.createdBy != 'SYSTEM' &&
                          q.createdBy != 'System';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isParentCustom ? const Color(0xFFFDE68A) : AppColors.border,
                            width: isParentCustom ? 1.5 : 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: color.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(color: color.withOpacity(0.3)),
                                      ),
                                      child: Text(
                                        q.subject,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: color,
                                        ),
                                      ),
                                    ),
                                    if (isParentCustom) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF3C7),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0xFFF59E0B)),
                                        ),
                                        child: const Text(
                                          '⭐ Buatan Ortu',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFF92400E),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryLight,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Usia ${q.targetAgeMin}-${q.targetAgeMax} Thn',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              q.questionText,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                                height: 1.3,
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Option Pills
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: List.generate(q.options.length, (optIdx) {
                                final isCorrect = optIdx == q.correctIndex;
                                final letters = ['A', 'B', 'C', 'D'];
                                final letter = optIdx < letters.length ? letters[optIdx] : '$optIdx';

                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isCorrect ? const Color(0xFFECFDF5) : AppColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isCorrect ? AppColors.accentGreen : AppColors.border,
                                      width: isCorrect ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '$letter. ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: isCorrect ? AppColors.accentGreen : AppColors.textSecondary,
                                        ),
                                      ),
                                      Text(
                                        q.options[optIdx],
                                        style: TextStyle(
                                          fontWeight: isCorrect ? FontWeight.w700 : FontWeight.w500,
                                          fontSize: 12,
                                          color: isCorrect ? AppColors.accentGreen : AppColors.textPrimary,
                                        ),
                                      ),
                                      if (isCorrect) ...[
                                        const SizedBox(width: 4),
                                        const Icon(Icons.check_circle_rounded,
                                            size: 14, color: AppColors.accentGreen),
                                      ],
                                    ],
                                  ),
                                );
                              }),
                            ),

                            if (q.explanation != null && q.explanation!.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFFFBEB),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '💡 ${q.explanation}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            ],

                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Oleh: ${q.createdBy}',
                                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                      onPressed: () => _showAddEditQuestionDialog(q),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.gradePoor),
                                      onPressed: () => _deleteQuestionConfirm(q),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
