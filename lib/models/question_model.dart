class QuestionModel {
  final String id;
  final String subject; // "Matematika", "Bahasa Inggris", "Pendidikan Kewarganegaraan", "Bahasa Arab", "Science", "Ilmu Pengetahuan Alam"
  final int targetAgeMin;
  final int targetAgeMax;
  final String questionText;
  final String? imageUrl;
  final String? iconName; // e.g. "calculate", "menu_book", "flag", etc.
  final List<String> options;
  final int correctIndex;
  final String? explanation; // "Tahukah Kamu?" educational trivia
  final String createdBy; // "SYSTEM" or parent user id
  final String visibility; // "public" (default by age) or "private" (parent-owned)

  QuestionModel({
    required this.id,
    required this.subject,
    required this.targetAgeMin,
    required this.targetAgeMax,
    required this.questionText,
    this.imageUrl,
    this.iconName,
    required this.options,
    required this.correctIndex,
    this.explanation,
    this.createdBy = 'SYSTEM',
    String? visibility,
  }) : visibility = visibility ?? (createdBy == 'SYSTEM' ? 'public' : 'private');

  bool get isPublic => visibility == 'public';
  bool get isPrivate => visibility == 'private';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'subject': subject,
      'targetAgeMin': targetAgeMin,
      'targetAgeMax': targetAgeMax,
      'questionText': questionText,
      'imageUrl': imageUrl,
      'iconName': iconName,
      'options': options,
      'correctIndex': correctIndex,
      'explanation': explanation,
      'createdBy': createdBy,
      'visibility': visibility,
    };
  }

  factory QuestionModel.fromMap(Map<String, dynamic> map) {
    final createdBy = map['createdBy'] ?? 'SYSTEM';
    return QuestionModel(
      id: map['id'] ?? '',
      subject: map['subject'] ?? 'Matematika',
      targetAgeMin: (map['targetAgeMin'] as num?)?.toInt() ?? 6,
      targetAgeMax: (map['targetAgeMax'] as num?)?.toInt() ?? 8,
      questionText: map['questionText'] ?? '',
      imageUrl: map['imageUrl'],
      iconName: map['iconName'],
      options: List<String>.from(map['options'] ?? []),
      correctIndex: (map['correctIndex'] as num?)?.toInt() ?? 0,
      explanation: map['explanation'],
      createdBy: createdBy,
      visibility: map['visibility'] ?? (createdBy == 'SYSTEM' ? 'public' : 'private'),
    );
  }

  QuestionModel copyWith({
    String? id,
    String? subject,
    int? targetAgeMin,
    int? targetAgeMax,
    String? questionText,
    String? imageUrl,
    String? iconName,
    List<String>? options,
    int? correctIndex,
    String? explanation,
    String? createdBy,
    String? visibility,
  }) {
    final nextCreatedBy = createdBy ?? this.createdBy;
    return QuestionModel(
      id: id ?? this.id,
      subject: subject ?? this.subject,
      targetAgeMin: targetAgeMin ?? this.targetAgeMin,
      targetAgeMax: targetAgeMax ?? this.targetAgeMax,
      questionText: questionText ?? this.questionText,
      imageUrl: imageUrl ?? this.imageUrl,
      iconName: iconName ?? this.iconName,
      options: options ?? this.options,
      correctIndex: correctIndex ?? this.correctIndex,
      explanation: explanation ?? this.explanation,
      createdBy: nextCreatedBy,
      visibility: visibility ?? this.visibility,
    );
  }
}
