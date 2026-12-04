import 'dart:convert';

class QuizHistoryModel {
  final String id;
  final String childUsername;
  final String childName;
  final int score;
  final bool isPassed;
  final int correctCount;
  final int totalQuestions;
  final String subject;
  final int timestamp; // Milliseconds since epoch

  QuizHistoryModel({
    required this.id,
    required this.childUsername,
    required this.childName,
    required this.score,
    required this.isPassed,
    required this.correctCount,
    required this.totalQuestions,
    required this.subject,
    required this.timestamp,
  });

  /// Formats timestamp into [dd:mm:yyyy hh:mm:ss]
  String get formattedDateTime {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year.toString();
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    final second = dt.second.toString().padLeft(2, '0');
    return '$day:$month:$year $hour:$minute:$second';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'childUsername': childUsername,
      'childName': childName,
      'score': score,
      'isPassed': isPassed,
      'correctCount': correctCount,
      'totalQuestions': totalQuestions,
      'subject': subject,
      'timestamp': timestamp,
    };
  }

  factory QuizHistoryModel.fromMap(Map<String, dynamic> map) {
    return QuizHistoryModel(
      id: map['id'] ?? '',
      childUsername: map['childUsername'] ?? '',
      childName: map['childName'] ?? '',
      score: (map['score'] as num?)?.toInt() ?? 0,
      isPassed: map['isPassed'] ?? false,
      correctCount: (map['correctCount'] as num?)?.toInt() ?? 0,
      totalQuestions: (map['totalQuestions'] as num?)?.toInt() ?? 5,
      subject: map['subject'] ?? 'Umum',
      timestamp: (map['timestamp'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory QuizHistoryModel.fromJson(String source) => QuizHistoryModel.fromMap(jsonDecode(source));
}
