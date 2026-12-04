import 'dart:math';
import '../models/question_model.dart';
import '../models/settings_model.dart';

class ShuffledQuestion {
  final QuestionModel original;
  final List<String> shuffledOptions;
  final int correctOptionIndexInShuffled;

  ShuffledQuestion({
    required this.original,
    required this.shuffledOptions,
    required this.correctOptionIndexInShuffled,
  });
}

class QuizService {
  static final RegExp _emojiRegex = RegExp(
    r'(\u00a9|\u00ae|[\u2000-\u3300]|\ud83c[\ud000-\udfff]|\ud83d[\ud000-\udfff]|\ud83e[\ud000-\udfff]|[\u{1F000}-\u{1FFFF}]|[\u{2600}-\u{27BF}])',
    unicode: true,
  );

  static String _stripEmojis(String text) {
    return text.replaceAll(_emojiRegex, '').replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static String _cleanOption(String text) {
    var s = text.trim();
    s = s.replaceAll('⭐', '').trim();
    return s.replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Sanitizes question options to enforce absolute visual parity:
  /// - Either ALL options contain visual illustration emojis (e.g. 🍎, 🍌, 🍊, 🍇)
  /// - OR all options are clean plain text (e.g. numbers, words, sentences)
  /// If only SOME options have emojis (e.g. only the correct answer), strips emojis from ALL options
  /// completely eliminating any giveaway pattern for the child.
  static List<String> sanitizeOptions(List<String> options) {
    final cleaned = options.map(_cleanOption).toList();
    final withEmoji = cleaned.where((opt) => _emojiRegex.hasMatch(opt)).toList();

    // If not ALL options have an emoji, strip emojis from ALL options so they become uniform plain text!
    if (withEmoji.isNotEmpty && withEmoji.length < cleaned.length) {
      return cleaned.map(_stripEmojis).toList();
    }

    // If ALL options have emoji, ensure no trailing duplicate emojis:
    if (withEmoji.length == cleaned.length) {
      return cleaned.map((opt) {
        final matchFirst = _emojiRegex.firstMatch(opt);
        if (matchFirst != null && matchFirst.start == 0) {
          final prefix = opt.substring(0, matchFirst.end);
          final rest = opt.substring(matchFirst.end).trim();
          final restStripped = rest.replaceAll(_emojiRegex, '').trim();
          return '$prefix $restStripped'.replaceAll(RegExp(r'\s+'), ' ').trim();
        }
        return opt;
      }).toList();
    }

    return cleaned;
  }

  /// Generates a randomized quiz session for a child based on their age, current settings,
  /// and excluded question IDs from recent sessions (sliding window of 5 sessions)
  static List<ShuffledQuestion> generateQuizSession({
    required List<QuestionModel> allQuestions,
    required SettingsModel settings,
    required int childAge,
    List<String> excludedQuestionIds = const [],
  }) {
    // 1. Filter by enabled subjects and target age
    var filtered = allQuestions.where((q) {
      final subjectMatch = settings.enabledSubjects.contains(q.subject);
      // Age match: target age range overlaps with child age (with slight tolerance)
      final ageMatch = (childAge >= q.targetAgeMin - 1) && (childAge <= q.targetAgeMax + 1);
      return subjectMatch && ageMatch;
    }).toList();

    // If too few match age strictly, fallback to all enabled subjects
    if (filtered.length < settings.questionCount) {
      filtered = allQuestions.where((q) => settings.enabledSubjects.contains(q.subject)).toList();
    }

    // If still too few, use all questions
    if (filtered.length < settings.questionCount) {
      filtered = List.from(allQuestions);
    }

    final random = Random();

    // 2. Separate into fresh candidates (not appeared in last 5 sessions) and recycled candidates
    final fresh = filtered.where((q) => !excludedQuestionIds.contains(q.id)).toList()..shuffle(random);
    final recycled = filtered.where((q) => excludedQuestionIds.contains(q.id)).toList()..shuffle(random);

    final selected = <QuestionModel>[];
    final needed = min(settings.questionCount, filtered.length);

    // Prioritize fresh questions so questions do NOT repeat from session 1 to 5!
    if (fresh.length >= needed) {
      selected.addAll(fresh.take(needed));
    } else {
      selected.addAll(fresh);
      final remainingSlots = needed - selected.length;
      selected.addAll(recycled.take(remainingSlots));
    }

    // Shuffle the final quiz question order
    selected.shuffle(random);

    // 3. Randomize answer options for each question with anti-cheat parity enforcement
    return selected.map((q) {
      final sanitizedOptions = sanitizeOptions(q.options);
      final correctAnswer = sanitizedOptions[q.correctIndex];
      final optionsCopy = List<String>.from(sanitizedOptions);
      optionsCopy.shuffle(random);
      final newCorrectIndex = optionsCopy.indexOf(correctAnswer);

      return ShuffledQuestion(
        original: q,
        shuffledOptions: optionsCopy,
        correctOptionIndexInShuffled: newCorrectIndex,
      );
    }).toList();
  }

  /// Calculates a score on a scale of 10 to 100
  static int calculateScore(int correctCount, int totalQuestions) {
    if (totalQuestions <= 0) return 10;
    if (correctCount == 0) return 10;
    // Scale from 10 to 100
    final rawRatio = correctCount / totalQuestions;
    final score = (rawRatio * 90 + 10).round();
    return score.clamp(10, 100);
  }
}
