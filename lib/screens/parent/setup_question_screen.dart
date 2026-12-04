import 'package:flutter/material.dart';
import '../../models/settings_model.dart';
import '../../services/storage_service.dart';
import '../../services/free_space_sync_service.dart';
import '../../services/mdm_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/custom_button.dart';

class SetupQuestionScreen extends StatefulWidget {
  const SetupQuestionScreen({super.key});

  @override
  State<SetupQuestionScreen> createState() => _SetupQuestionScreenState();
}

class _SetupQuestionScreenState extends State<SetupQuestionScreen> {
  final _storage = StorageService();
  final _customIntervalController = TextEditingController();
  late SettingsModel _settings;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _customIntervalController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    var s = await _storage.getSettings();
    if (s.intervalMinutes == 30) {
      s = s.copyWith(intervalMinutes: 60);
      await _storage.saveSettings(s);
    }
    setState(() {
      _settings = s;
      _customIntervalController.text = s.intervalMinutes.toString();
      _isLoading = false;
    });
  }

  Future<void> _saveSettings() async {
    if (_settings.enabledSubjects.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal satu mata pelajaran!'),
          backgroundColor: AppColors.gradePoor,
        ),
      );
      return;
    }

    final customMins = int.tryParse(_customIntervalController.text.trim());
    if (customMins != null && customMins > 0) {
      _settings = _settings.copyWith(intervalMinutes: customMins);
    }

    setState(() => _isSaving = true);

    try {
      // 1. Save settings locally
      await _storage.saveSettings(_settings);

      // 2. Adjust remaining seconds for all child users if their current remaining exceeds new interval
      final users = await _storage.getUsers();
      final children = users.where((u) => u.isAnak);
      final newSeconds = _settings.intervalMinutes * 60;

      for (final child in children) {
        final curSecs = await _storage.getRemainingSeconds(child.username);
        if (curSecs > newSeconds || curSecs <= 0) {
          await _storage.setRemainingSeconds(child.username, newSeconds);
        }
      }

      // 3. Update native service on this device (if child session is active)
      await MdmService.updateRemainingSeconds(newSeconds);

      // 4. Broadcast updated settings to other device (HP Anak) via cloud sync
      await FreeSpaceSyncService.broadcastSettings(_settings);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pengaturan berhasil disimpan! Interval quiz diset ${_settings.intervalMinutes} menit.',
          ),
          backgroundColor: AppColors.accentGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan pengaturan: $e'),
          backgroundColor: AppColors.gradePoor,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Page Header Description
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                children: [
                  Icon(Icons.tune_rounded, color: AppColors.primary, size: 28),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Set Up Question & MDM Trigger',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Konfigurasi interval waktu interupsi, jumlah soal, dan mata pelajaran yang aktif.',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 1. Jumlah Pertanyaan (Min 5, Max 20)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '1. Jumlah Pertanyaan Tiap Sesi',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_settings.questionCount} Soal',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Minimal 5 soal dan maksimal 20 soal per sesi quiz.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: _settings.questionCount.toDouble(),
                    min: 5,
                    max: 20,
                    divisions: 15,
                    label: '${_settings.questionCount} Soal',
                    activeColor: AppColors.primary,
                    inactiveColor: AppColors.border,
                    onChanged: (val) {
                      setState(() {
                        _settings = _settings.copyWith(questionCount: val.round());
                      });
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Mata Pelajaran yang Diadakan (Checkbox)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '2. Mata Pelajaran yang Diadakan',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pilih kombinasi mata pelajaran menggunakan Checkbox di bawah ini:',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),

                  ...SettingsModel.allSubjects.map((subject) {
                    final isChecked = _settings.enabledSubjects.contains(subject);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isChecked ? AppColors.primaryLight.withOpacity(0.5) : AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isChecked ? AppColors.primary.withOpacity(0.4) : AppColors.border,
                        ),
                      ),
                      child: CheckboxListTile(
                        value: isChecked,
                        title: Text(
                          subject,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: isChecked ? FontWeight.w700 : FontWeight.w500,
                            color: isChecked ? AppColors.primary : AppColors.textPrimary,
                          ),
                        ),
                        secondary: Text(_getSubjectEmoji(subject), style: const TextStyle(fontSize: 22)),
                        activeColor: AppColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        onChanged: (val) {
                          setState(() {
                            final currentList = List<String>.from(_settings.enabledSubjects);
                            if (val == true) {
                              if (!currentList.contains(subject)) currentList.add(subject);
                            } else {
                              currentList.remove(subject);
                            }
                            _settings = _settings.copyWith(enabledSubjects: currentList);
                          });
                        },
                      ),
                    );
                  }).toList(),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 3. Jarak Waktu Quiz Diberikan (Interval Timer)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        '3. Interval Jarak Waktu Quiz',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${_settings.intervalMinutes} Menit',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.accentGreen,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Waktu screen time bebas bermain anak sebelum Fatherhood menginterupsi layar untuk sesi quiz. Bisa diset lebih kecil (misal: 1, 2, 5, 10, atau 15 menit).',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),

                  // Quick selection chips including smaller durations
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [1, 2, 5, 10, 15, 30, 45, 60, 90].map((mins) {
                      final isSelected = _settings.intervalMinutes == mins;
                      return ChoiceChip(
                        label: Text('$mins Menit'),
                        selected: isSelected,
                        selectedColor: AppColors.accentGreen,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          fontSize: 12,
                        ),
                        onSelected: (val) {
                          if (val) {
                            setState(() {
                              _settings = _settings.copyWith(intervalMinutes: mins);
                              _customIntervalController.text = mins.toString();
                            });
                          }
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),

                  // Custom Manual Minutes Input
                  TextField(
                    controller: _customIntervalController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Atau Masukkan Manual (Menit)',
                      hintText: 'Contoh: 1, 3, 7, atau 20',
                      suffixText: 'Menit',
                      prefixIcon: Icon(Icons.timer_outlined, color: AppColors.accentGreen),
                    ),
                    onChanged: (val) {
                      final parsed = int.tryParse(val.trim());
                      if (parsed != null && parsed > 0) {
                        setState(() {
                          _settings = _settings.copyWith(intervalMinutes: parsed);
                        });
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 4. Standar Nilai Kelulusan Quiz
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '4. Standar Nilai Kelulusan Quiz',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Evaluasi skala 10 - 100 dengan pesan motivasi otomatis:',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),

                  _buildGradeThresholdCard(
                    range: '10 – 60',
                    message: 'Kamu Perlu Belajar Lebih Giat',
                    action: 'Wajib ulangi quiz baru (device tetap terkunci)',
                    color: AppColors.gradePoor,
                    icon: Icons.cancel_outlined,
                  ),
                  const SizedBox(height: 10),
                  _buildGradeThresholdCard(
                    range: '61 – 79',
                    message: 'Sedikit lagi kamu berhasil',
                    action: 'Wajib ulangi quiz baru (device tetap terkunci)',
                    color: AppColors.accentYellow,
                    icon: Icons.sentiment_dissatisfied_rounded,
                  ),
                  const SizedBox(height: 10),
                  _buildGradeThresholdCard(
                    range: '80 – 100',
                    message: 'Yeaayy Kamu Cerdas',
                    action: 'Bisa melanjutkan aktivitas pada device ✅',
                    color: AppColors.accentGreen,
                    icon: Icons.check_circle_outline_rounded,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // Save Settings Button
            CustomGradientButton(
              text: 'Simpan Konfigurasi Quiz',
              icon: Icons.save_rounded,
              isLoading: _isSaving,
              onPressed: _saveSettings,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildGradeThresholdCard({
    required String range,
    required String message,
    required String action,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Nilai $range',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: color,
                      ),
                    ),
                    Text(
                      '"$message"',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        fontStyle: FontStyle.italic,
                        color: color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  action,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getSubjectEmoji(String subject) {
    switch (subject) {
      case 'Matematika':
        return '📐';
      case 'Bahasa Inggris':
        return '🔤';
      case 'Pendidikan Kewarganegaraan':
        return '🇮🇩';
      case 'Bahasa Arab':
        return '🕌';
      case 'Science':
        return '🔬';
      case 'Ilmu Pengetahuan Alam':
        return '🌿';
      default:
        return '📖';
    }
  }
}
