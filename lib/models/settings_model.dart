class SettingsModel {
  final int questionCount; // 5 to 20
  final List<String> enabledSubjects;
  final int intervalMinutes; // Frequency between quiz prompts
  final int minPassingScore; // Minimum score to unlock device (default 80)
  final List<String> scheduleFreeSpaceDays; // Days when quiz is completely bypassed (00:00 - 23:59)

  static const List<String> allSubjects = [
    'Matematika',
    'Bahasa Inggris',
    'Pendidikan Kewarganegaraan',
    'Bahasa Arab',
    'Science',
    'Ilmu Pengetahuan Alam',
  ];

  static const List<String> weekDays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  SettingsModel({
    this.questionCount = 10,
    List<String>? enabledSubjects,
    this.intervalMinutes = 60,
    this.minPassingScore = 80,
    List<String>? scheduleFreeSpaceDays,
  })  : enabledSubjects = enabledSubjects ?? List.from(allSubjects),
        scheduleFreeSpaceDays = scheduleFreeSpaceDays ?? [];

  static String getTodayName() {
    final now = DateTime.now();
    const dayMap = {
      1: 'Senin',
      2: 'Selasa',
      3: 'Rabu',
      4: 'Kamis',
      5: 'Jumat',
      6: 'Sabtu',
      7: 'Minggu',
    };
    return dayMap[now.weekday] ?? 'Senin';
  }

  static bool isTodayFreeSpace(List<String> scheduledDays) {
    if (scheduledDays.isEmpty) return false;
    final today = getTodayName();
    return scheduledDays.contains(today);
  }

  static String getEvaluationMessage(int score) {
    if (score < 61) {
      return 'Kamu Perlu Belajar Lebih Giat';
    } else if (score < 80) {
      return 'Sedikit lagi kamu berhasil';
    } else {
      return 'Yeaayy Kamu Cerdas';
    }
  }

  static bool isPassed(int score) {
    return score >= 80;
  }

  Map<String, dynamic> toMap() {
    return {
      'questionCount': questionCount,
      'enabledSubjects': enabledSubjects,
      'intervalMinutes': intervalMinutes,
      'minPassingScore': minPassingScore,
      'scheduleFreeSpaceDays': scheduleFreeSpaceDays,
    };
  }

  factory SettingsModel.fromMap(Map<String, dynamic> map) {
    return SettingsModel(
      questionCount: (map['questionCount'] as num?)?.toInt() ?? 10,
      enabledSubjects: map['enabledSubjects'] != null
          ? List<String>.from(map['enabledSubjects'])
          : null,
      intervalMinutes: (map['intervalMinutes'] as num?)?.toInt() ?? 60,
      minPassingScore: (map['minPassingScore'] as num?)?.toInt() ?? 80,
      scheduleFreeSpaceDays: map['scheduleFreeSpaceDays'] != null
          ? List<String>.from(map['scheduleFreeSpaceDays'])
          : [],
    );
  }

  SettingsModel copyWith({
    int? questionCount,
    List<String>? enabledSubjects,
    int? intervalMinutes,
    int? minPassingScore,
    List<String>? scheduleFreeSpaceDays,
  }) {
    return SettingsModel(
      questionCount: questionCount ?? this.questionCount,
      enabledSubjects: enabledSubjects ?? this.enabledSubjects,
      intervalMinutes: intervalMinutes ?? this.intervalMinutes,
      minPassingScore: minPassingScore ?? this.minPassingScore,
      scheduleFreeSpaceDays: scheduleFreeSpaceDays ?? this.scheduleFreeSpaceDays,
    );
  }
}
