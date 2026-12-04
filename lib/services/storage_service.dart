import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../models/question_model.dart';
import '../models/settings_model.dart';
import '../models/free_space_model.dart';
import '../models/quiz_history_model.dart';

class StorageService {
  static const String _keyUsers = 'fh_users';
  static const String _keyQuestions = 'fh_questions';
  static const String _keySettings = 'fh_settings';
  static const String _keyFreeSpace = 'fh_free_space';
  static const String _keyCurrentUser = 'fh_current_user';
  static const String _keyScreenTimeRemaining = 'fh_screen_time_seconds';
  static const String _keyDeviceLocked = 'fh_device_locked';
  static const String _keyLastQuizScore = 'fh_last_quiz_score_prefix';
  static const String _keyRecentQuestionsPrefix = 'fh_recent_questions_';
  static const String _keyLogoutLockoutUntil = 'fh_logout_lockout_until';
  static const String _keyLogoutFailedAttempts = 'fh_logout_failed_attempts';
  static const String _keyQuizHistoryPrefix = 'fh_quiz_history_';

  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  SharedPreferences? _prefs;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _prefs ??= await SharedPreferences.getInstance();
    _initialized = true;
    await _seedInitialDataIfNeeded();
  }

  // ================= USERS =================
  Future<List<UserModel>> getUsers() async {
    await init();
    final jsonStr = _prefs?.getString(_keyUsers);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final List decoded = jsonDecode(jsonStr);
      return decoded.map((e) => UserModel.fromMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveUsers(List<UserModel> users) async {
    await init();
    final encoded = jsonEncode(users.map((e) => e.toMap()).toList());
    await _prefs?.setString(_keyUsers, encoded);
  }

  Future<void> addUser(UserModel user) async {
    final list = await getUsers();
    list.removeWhere((u) => u.id == user.id || u.username == user.username);
    list.add(user);
    await saveUsers(list);
  }

  Future<void> updateUser(UserModel user) async {
    final list = await getUsers();
    final idx = list.indexWhere((u) => u.id == user.id);
    if (idx != -1) {
      list[idx] = user;
      await saveUsers(list);
    }
  }

  Future<void> deleteUser(String id) async {
    final list = await getUsers();
    list.removeWhere((u) => u.id == id);
    await saveUsers(list);
  }

  Future<UserModel?> authenticate(String username, String password) async {
    final list = await getUsers();
    for (final u in list) {
      if (u.username.trim().toLowerCase() == username.trim().toLowerCase() &&
          u.password == password) {
        return u;
      }
    }
    return null;
  }

  // ================= CURRENT SESSION =================
  Future<void> setCurrentUser(UserModel? user) async {
    await init();
    if (user == null) {
      await _prefs?.remove(_keyCurrentUser);
    } else {
      await _prefs?.setString(_keyCurrentUser, jsonEncode(user.toMap()));
    }
  }

  Future<UserModel?> getCurrentUser() async {
    await init();
    final jsonStr = _prefs?.getString(_keyCurrentUser);
    if (jsonStr == null) return null;
    try {
      return UserModel.fromMap(jsonDecode(jsonStr));
    } catch (_) {
      return null;
    }
  }

  // ================= QUESTIONS =================
  Future<List<QuestionModel>> getQuestions() async {
    await init();
    final jsonStr = _prefs?.getString(_keyQuestions);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final List decoded = jsonDecode(jsonStr);
      return decoded.map((e) => QuestionModel.fromMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveQuestions(List<QuestionModel> questions) async {
    await init();
    final encoded = jsonEncode(questions.map((e) => e.toMap()).toList());
    await _prefs?.setString(_keyQuestions, encoded);
  }

  Future<void> addQuestion(QuestionModel question) async {
    final list = await getQuestions();
    // Insert at index 0 so newly created/custom questions always appear at the top!
    list.insert(0, question);
    await saveQuestions(list);
  }

  Future<void> updateQuestion(QuestionModel question) async {
    final list = await getQuestions();
    final idx = list.indexWhere((q) => q.id == question.id);
    if (idx != -1) {
      list[idx] = question;
      await saveQuestions(list);
    }
  }

  Future<void> deleteQuestion(String id) async {
    final list = await getQuestions();
    list.removeWhere((q) => q.id == id);
    await saveQuestions(list);
  }

  // ================= SETTINGS =================
  Future<SettingsModel> getSettings() async {
    await init();
    final jsonStr = _prefs?.getString(_keySettings);
    if (jsonStr == null) return SettingsModel();
    try {
      return SettingsModel.fromMap(jsonDecode(jsonStr));
    } catch (_) {
      return SettingsModel();
    }
  }

  Future<void> saveSettings(SettingsModel settings) async {
    await init();
    await _prefs?.setString(_keySettings, jsonEncode(settings.toMap()));
  }

  // ================= FREE SPACE REQUESTS =================
  Future<List<FreeSpaceRequestModel>> getFreeSpaceRequests() async {
    await init();
    final jsonStr = _prefs?.getString(_keyFreeSpace);
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final List decoded = jsonDecode(jsonStr);
      return decoded.map((e) => FreeSpaceRequestModel.fromMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveFreeSpaceRequests(List<FreeSpaceRequestModel> list) async {
    await init();
    final encoded = jsonEncode(list.map((e) => e.toMap()).toList());
    await _prefs?.setString(_keyFreeSpace, encoded);
  }

  Future<void> addFreeSpaceRequest(FreeSpaceRequestModel req) async {
    final list = await getFreeSpaceRequests();
    list.insert(0, req);
    await saveFreeSpaceRequests(list);
  }

  Future<void> updateFreeSpaceRequest(FreeSpaceRequestModel req) async {
    final list = await getFreeSpaceRequests();
    final idx = list.indexWhere((r) => r.id == req.id);
    if (idx != -1) {
      list[idx] = req;
      await saveFreeSpaceRequests(list);
    }
  }

  // ================= DEVICE MONITOR / SCREEN TIME =================
  Future<int> getRemainingSeconds(String childUsername) async {
    await init();
    return _prefs?.getInt('${_keyScreenTimeRemaining}_$childUsername') ?? (60 * 60);
  }

  Future<void> setRemainingSeconds(String childUsername, int seconds) async {
    await init();
    await _prefs?.setInt('${_keyScreenTimeRemaining}_$childUsername', seconds);
  }

  Future<bool> isDeviceLocked(String childUsername) async {
    await init();
    return _prefs?.getBool('${_keyDeviceLocked}_$childUsername') ?? false;
  }

  Future<void> setDeviceLocked(String childUsername, bool locked) async {
    await init();
    await _prefs?.setBool('${_keyDeviceLocked}_$childUsername', locked);
  }

  Future<int?> getLastQuizScore(String childUsername) async {
    await init();
    return _prefs?.getInt('${_keyLastQuizScore}_$childUsername');
  }

  Future<void> setLastQuizScore(String childUsername, int score) async {
    await init();
    await _prefs?.setInt('${_keyLastQuizScore}_$childUsername', score);
  }

  // ================= QUIZ SCORE HISTORY (STRICT MAX 10 ROWS) =================
  Future<List<QuizHistoryModel>> getQuizScoreHistory(String childUsername) async {
    await init();
    final jsonStr = _prefs?.getString('$_keyQuizHistoryPrefix$childUsername');
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final List decoded = jsonDecode(jsonStr);
      return decoded.map((e) => QuizHistoryModel.fromMap(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> addQuizScoreHistory(String childUsername, QuizHistoryModel item) async {
    await init();
    final list = await getQuizScoreHistory(childUsername);
    // Insert at index 0 (latest first)
    list.insert(0, item);
    // Strictly cap at max 10 rows
    final capped = list.length > 10 ? list.sublist(0, 10) : list;
    final encoded = jsonEncode(capped.map((e) => e.toMap()).toList());
    await _prefs?.setString('$_keyQuizHistoryPrefix$childUsername', encoded);
  }

  // ================= RECENT QUESTIONS (SLIDING WINDOW OF 5 SESSIONS) =================
  Future<List<String>> getRecentQuestionIds(String childUsername) async {
    await init();
    final jsonStr = _prefs?.getString('$_keyRecentQuestionsPrefix$childUsername');
    if (jsonStr == null || jsonStr.isEmpty) return [];
    try {
      final List decoded = jsonDecode(jsonStr);
      final allIds = <String>[];
      for (final session in decoded) {
        if (session is List) {
          allIds.addAll(session.map((e) => e.toString()));
        }
      }
      return allIds;
    } catch (_) {
      return [];
    }
  }

  Future<void> recordQuizSessionQuestionIds(String childUsername, List<String> questionIds) async {
    await init();
    final key = '$_keyRecentQuestionsPrefix$childUsername';
    List<List<String>> sessionHistory = [];
    final jsonStr = _prefs?.getString(key);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final List decoded = jsonDecode(jsonStr);
        sessionHistory = decoded.map((s) => (s as List).map((e) => e.toString()).toList()).toList();
      } catch (_) {}
    }

    sessionHistory.add(questionIds);

    // Point 5: Keep only the last 5 sessions! Questions from session 1 are eligible again in session 6
    if (sessionHistory.length > 5) {
      sessionHistory = sessionHistory.sublist(sessionHistory.length - 5);
    }

    await _prefs?.setString(key, jsonEncode(sessionHistory));
  }

  // ================= PARENT LOGOUT LOCKOUT & ATTEMPTS =================
  Future<DateTime?> getLogoutLockoutUntil() async {
    await init();
    final str = _prefs?.getString(_keyLogoutLockoutUntil);
    if (str == null) return null;
    try {
      return DateTime.parse(str);
    } catch (_) {
      return null;
    }
  }

  Future<void> setLogoutLockoutUntil(DateTime? until) async {
    await init();
    if (until == null) {
      await _prefs?.remove(_keyLogoutLockoutUntil);
    } else {
      await _prefs?.setString(_keyLogoutLockoutUntil, until.toIso8601String());
    }
  }

  Future<int> getLogoutFailedAttempts() async {
    await init();
    return _prefs?.getInt(_keyLogoutFailedAttempts) ?? 0;
  }

  Future<void> setLogoutFailedAttempts(int attempts) async {
    await init();
    await _prefs?.setInt(_keyLogoutFailedAttempts, attempts);
  }

  // ================= SEED INITIAL DATA =================
  Future<void> _seedInitialDataIfNeeded() async {
    // Seed Users if empty
    final existingUsers = _prefs?.getString(_keyUsers);
    if (existingUsers == null || existingUsers.isEmpty) {
      final seedUsers = [
        UserModel(
          id: 'F0001',
          nama: 'Dhirash Raiseiya S',
          username: 'dhirash.sanofela',
          idOrtu1: 'F0003',
          idOrtu2: 'F0003',
          email: 'raiseiyasanofela17@gmail.com',
          role: 'Anak',
          password: 'Dhirash123@',
          usia: 6,
        ),
        UserModel(
          id: 'F0002',
          nama: 'Dhevranzo Rafazya S',
          username: 'dhevranzo.sanofela',
          idOrtu1: 'F0004',
          idOrtu2: 'F0004',
          email: 'dhevranzo.sanofela24@gmail.com',
          role: 'Anak',
          password: 'Ndhev123@',
          usia: 8,
        ),
        UserModel(
          id: 'F0003',
          nama: 'F_E_W',
          username: 'febrioertianto',
          idOrtu1: null,
          idOrtu2: null,
          email: 'febrioertianto@gmail.com',
          role: 'Orang Tua',
          password: 'Ayah123@',
          usia: null,
        ),
        UserModel(
          id: 'F0004',
          nama: 'Buna Bela',
          username: 'begabriella',
          idOrtu1: null,
          idOrtu2: null,
          email: 'begabriella@gmail.com',
          role: 'Orang Tua',
          password: 'Bunda123@',
          usia: null,
        ),
      ];
      final encoded = jsonEncode(seedUsers.map((e) => e.toMap()).toList());
      await _prefs?.setString(_keyUsers, encoded);
    }

    // Seed Settings if empty or upgrade default 30m to 60m
    const migration60mKey = 'has_migrated_to_60m_v106_final';
    if (_prefs?.getBool(migration60mKey) != true) {
      final existingSettingsStr = _prefs?.getString(_keySettings);
      if (existingSettingsStr == null) {
        final defaultSettings = SettingsModel(
          questionCount: 10,
          enabledSubjects: SettingsModel.allSubjects,
          intervalMinutes: 60,
          minPassingScore: 80,
        );
        await _prefs?.setString(_keySettings, jsonEncode(defaultSettings.toMap()));
      } else {
        try {
          final currentSettings = SettingsModel.fromMap(jsonDecode(existingSettingsStr));
          if (currentSettings.intervalMinutes == 30) {
            final updated = currentSettings.copyWith(intervalMinutes: 60);
            await _prefs?.setString(_keySettings, jsonEncode(updated.toMap()));
          }
        } catch (_) {}
      }

      // Upgrade existing child remaining seconds from 1800 (30m) or 0 to 3600 (60m)
      final users = await getUsers();
      for (final u in users) {
        if (u.isAnak) {
          final cur = _prefs?.getInt('${_keyScreenTimeRemaining}_${u.username}');
          if (cur == null || cur == 30 * 60) {
            await _prefs?.setInt('${_keyScreenTimeRemaining}_${u.username}', 60 * 60);
          }
        }
      }
      await _prefs?.setBool(migration60mKey, true);
    }

    // Seed Starter Questions if empty or refresh with visual anti-cheat parity
    const migrationAntiCheatKey = 'has_migrated_anticheat_v109_clean_bank';
    final existingQuestions = _prefs?.getString(_keyQuestions);
    final starterQuestions = _generateStarterQuestions();
    if (existingQuestions == null || existingQuestions.isEmpty) {
      final encoded = jsonEncode(starterQuestions.map((e) => e.toMap()).toList());
      await _prefs?.setString(_keyQuestions, encoded);
      await _prefs?.setBool(migrationAntiCheatKey, true);
    } else {
      try {
        final List decoded = jsonDecode(existingQuestions);
        final currentList = decoded.map((e) => QuestionModel.fromMap(e)).toList();
        if (_prefs?.getBool(migrationAntiCheatKey) != true) {
          // One-time auto-upgrade to anti-cheat clean bank:
          // Preserve custom questions created by parents
          final parentQuestions = currentList.where((q) => q.createdBy != 'SYSTEM' && q.createdBy != 'System').toList();
          final merged = [...parentQuestions, ...starterQuestions];
          await _prefs?.setString(_keyQuestions, jsonEncode(merged.map((e) => e.toMap()).toList()));
          await _prefs?.setBool(migrationAntiCheatKey, true);
        } else {
          bool updated = false;
          for (final q in starterQuestions) {
            final idx = currentList.indexWhere((existing) => existing.id == q.id);
            if (idx != -1) {
              if (currentList[idx].iconName != q.iconName || currentList[idx].options != q.options) {
                currentList[idx] = q;
                updated = true;
              }
            } else {
              currentList.add(q);
              updated = true;
            }
          }
          if (updated) {
            await _prefs?.setString(_keyQuestions, jsonEncode(currentList.map((e) => e.toMap()).toList()));
          }
        }
      } catch (_) {}
    }
  }

  List<QuestionModel> _generateStarterQuestions() {
    return [
      QuestionModel(
        id: 'M01',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Berapakah hasil dari penjumlahan apel berikut?',
        iconName: '🍎 🍎 🍎 🍎   ➕   🍎 🍎 🍎',
        options: ['6 Apel', '7 Apel', '8 Apel', '9 Apel'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? 4 apel ditambah 3 apel menghasilkan 7 apel segar!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M02',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Ayah membelikan 8 buah jeruk. Dhirash memakan 2 jeruk. Berapa sisa jeruk Ayah?',
        iconName: '🍊 🍊 🍊 🍊 🍊 🍊 🍊 🍊',
        options: ['4 Jeruk', '5 Jeruk', '6 Jeruk', '7 Jeruk'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Pengurangan 8 dikurangi 2 menghasilkan 6 jeruk segar kaya vitamin C!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M03',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bangun datar pada gambar yang memiliki 3 sisi dan 3 sudut disebut...',
        iconName: '🔺',
        options: ['🟦 Persegi', '🔺 Segitiga', '⚪ Lingkaran', '▭ Persegi Panjang'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Piramida di Mesir dan potongan pizza berbentuk segitiga loh!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M04',
        subject: 'Matematika',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Berapakah hasil dari perkalian 6 x 4 ?',
        options: ['20', '22', '24', '28'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Perkalian adalah penjumlahan berulang: 6 + 6 + 6 + 6 = 24.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M05',
        subject: 'Matematika',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Ibu memiliki 20 kue dan dibagikan sama rata kepada 4 anak. Berapa kue yang didapat setiap anak?',
        iconName: '🧁 🧁 🧁 🧁',
        options: ['4 Kue', '5 Kue', '6 Kue', '7 Kue'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? 20 dibagi 4 adalah 5. Berbagi kue dengan teman adalah perbuatan terpuji!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M06',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Berapakah jumlah jari tangan kanan dan jari tangan kiri bila digabung?',
        iconName: '🖐️   ➕   🖐️',
        options: ['8 Jari', '9 Jari', '10 Jari', '12 Jari'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? 5 jari tangan kanan ditambah 5 jari tangan kiri berjumlah 10 jari!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M07',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Satu ekor ayam memiliki 2 kaki. Berapa jumlah kaki dari 3 ekor ayam?',
        iconName: '🐔  🐔  🐔',
        options: ['4 Kaki', '5 Kaki', '6 Kaki', '8 Kaki'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? 2 + 2 + 2 = 6 kaki ayam!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M08',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bentuk uang koin logam dan roda sepeda menyerupai bangun datar...',
        iconName: '🪙   🚲',
        options: ['🟦 Persegi', '🔺 Segitiga', '⚪ Lingkaran', '⬡ Segienam'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Lingkaran tidak memiliki sudut sehingga roda bisa menggelinding dengan mulus!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M09',
        subject: 'Matematika',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Bilangan genap tepat setelah angka 8 adalah...',
        options: ['9', '10', '11', '12'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Bilangan genap loncat 2 angka: 2, 4, 6, 8, lalu 10!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M10',
        subject: 'Matematika',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Berapakah hasil dari 15 dikurangi 7 ?',
        options: ['6', '7', '8', '9'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? 15 - 7 = 8. Kamu bisa membuktikannya dengan 8 + 7 = 15!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M11',
        subject: 'Matematika',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Jarum pendek jam menunjuk angka 3 dan jarum panjang di angka 12, menunjukkan waktu...',
        options: ['Pukul 12.03', 'Pukul 03.00', 'Pukul 03.12', 'Pukul 06.00'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Jarum pendek menunjukkan jam, jarum panjang menunjukkan menit.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M12',
        subject: 'Matematika',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Berapakah hasil dari perkalian 7 x 3 ?',
        options: ['18', '20', '21', '24'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? 7 dikalikan 3 sama dengan 21!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M13',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Berapakah hasil dari penjumlahan pensil berikut?',
        iconName: '✏️ ✏️ ✏️ ✏️ ✏️   ➕   ✏️ ✏️ ✏️ ✏️',
        options: ['7 Pensil', '8 Pensil', '9 Pensil', '10 Pensil'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? 5 pensil ditambah 4 pensil menghasilkan 9 pensil tulis yang rapi!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M14',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Ibu memberikan 10 buah permen manis. Dhirash memakan 3 buah. Berapa sisa permen sekarang?',
        iconName: '🍬 🍬 🍬 🍬 🍬 🍬 🍬 🍬 🍬 🍬',
        options: ['6 Permen', '7 Permen', '8 Permen', '9 Permen'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? 10 dikurangi 3 sama dengan 7 permen. Ingat rajin menggosok gigi ya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M15',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Urutan bilangan dari yang TERKECIL berikut yang tepat adalah...',
        iconName: '🔢 3, 1, 4, 2',
        options: ['4, 3, 2, 1', '1, 2, 3, 4', '2, 1, 3, 4', '3, 2, 1, 4'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Mengurutkan maju dari yang paling kecil dimulai dari 1, 2, 3, lalu 4!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M16',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Manakah kelompok benda yang jumlahnya LEBIH BANYAK?',
        iconName: '⚽ 4 Bola  vs  🎈 7 Balon',
        options: ['⚽ 4 Bola', '🎈 7 Balon', '🚗 3 Mobil', '🚲 2 Sepeda'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Angka 7 lebih besar dari angka 4, sehingga 7 balon lebih banyak dari 4 bola!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M17',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Benda seperti dadu dan kotak kado berbentuk bangun ruang...',
        iconName: '🎲   🎁',
        options: ['🔵 Bola', '🧊 Kubus', '🔺 Kerucut', '🥫 Tabung'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Kubus memiliki 6 sisi persegi yang sama besar dan datar!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M18',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Lengkapilah urutan bilangan lompat dua berikut: 2, 4, 6, ..., 10',
        iconName: '🐰 2 ➔ 4 ➔ 6 ➔ ❓ ➔ 10',
        options: ['7', '8', '9', '11'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Bilangan loncat dua setelah angka 6 adalah 6 + 2 = 8!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M19',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Adik meniup 9 balon warna-warni. Tiba-tiba 4 balon meletus. Berapa balon adik yang masih utuh?',
        iconName: '🎈 🎈 🎈 🎈 🎈 🎈 🎈 🎈 🎈',
        options: ['4 Balon', '5 Balon', '6 Balon', '7 Balon'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? 9 dikurangi 4 sama dengan 5 balon yang masih terbang indah!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M20',
        subject: 'Matematika',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Dua lembar uang kertas pecahan Rp2.000 bernilai sama dengan...',
        iconName: '💵 Rp2.000 + 💵 Rp2.000',
        options: ['Rp3.000', 'Rp4.000', 'Rp5.000', 'Rp6.000'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? 2.000 + 2.000 = 4.000 rupiah!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'M21',
        subject: 'Matematika',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bangun datar yang memiliki 4 sisi sama panjang dan 4 sudut siku-siku adalah...',
        iconName: '📐',
        options: ['🟦 Persegi', '🔺 Segitiga', '⚪ Lingkaran', '⬡ Segienam'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Persegi memiliki 4 sisi yang semuanya persis sama panjang!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E01',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Apa bahasa Inggris dari warna kuning cerah pada gambar?',
        iconName: '🟡   🍌   ☀️',
        options: ['🔴 Red', '🔵 Blue', '🟡 Yellow', '🟢 Green'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Warna Yellow melambangkan keceriaan matahari dan buah pisang yang manis!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E02',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Hewan yang bisa terbang dan berkicau di pohon dalam bahasa Inggris adalah...',
        iconName: '🐦   🌳',
        options: ['🐟 Fish', '🐦 Bird', '🐱 Cat', '🐶 Dog'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Bird" berarti burung. Burung terkecil di dunia adalah burung kolibri!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E03',
        subject: 'Bahasa Inggris',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'What is the English word for "Buku" in the picture?',
        iconName: '📚   📖',
        options: ['✏️ Pencil', '📚 Book', '🎒 Bag', '📏 Ruler'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Membaca "Book" setiap hari dapat membuka jendela pengetahuan dunia.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E04',
        subject: 'Bahasa Inggris',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Ucapan salam saat menyapa teman di pagi hari adalah...',
        iconName: '🌅   👋',
        options: ['Good Night', 'Good Afternoon', 'Good Morning', 'Good Bye'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? "Good Morning" diucapkan dari fajar hingga siang hari untuk menyebarkan semangat!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E05',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Buah manis berwarna merah bernama "Apple" pada gambar adalah...',
        iconName: '🍎   🍏',
        options: ['🍊 Jeruk', '🍌 Pisang', '🍎 Apel', '🍇 Anggur'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? An apple a day keeps the doctor away!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E06',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Hewan peliharaan lucu yang bersuara "meow" dalam Bahasa Inggris disebut...',
        iconName: '🐱   🐾',
        options: ['🐶 Dog', '🐱 Cat', '🐰 Rabbit', '🦆 Duck'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Cat" artinya kucing. Kucing suka sekali dielus bulunya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E07',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka 5 dalam Bahasa Inggris adalah...',
        iconName: '1️⃣  2️⃣  3️⃣  4️⃣  5️⃣',
        options: ['Three (3)', 'Four (4)', 'Five (5)', 'Six (6)'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Urutannya: One, Two, Three, Four, Five!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E08',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Panggilan kasih untuk Ibu dalam Bahasa Inggris adalah...',
        options: ['Father', 'Mother', 'Brother', 'Sister'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Mother" artinya Ibu atau Bunda tercinta!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E09',
        subject: 'Bahasa Inggris',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Ketika diberi hadiah oleh teman, kita mengucapkan...',
        options: ['Sorry', 'Thank you', 'Excuse me', 'Good bye'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Thank you" artinya terima kasih, kata ajaib untuk menunjukkan rasa syukur!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E10',
        subject: 'Bahasa Inggris',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Warna langit cerah dan air laut dalam Bahasa Inggris disebut...',
        options: ['Red', 'Blue', 'White', 'Black'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Blue" berarti warna biru yang tenang dan menyejukkan.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E11',
        subject: 'Bahasa Inggris',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Benda di tempat pensil bernama "Pencil" berfungsi untuk...',
        options: ['Menghapus tulisan', 'Menulis dan menggambar', 'Menggunting kertas', 'Mengukur panjang'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Pencil" artinya pensil, sedangkan penghapus adalah "Eraser".',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E12',
        subject: 'Bahasa Inggris',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Hewan air yang berenang dengan sirip dalam Bahasa Inggris adalah...',
        options: ['Horse', 'Fish', 'Bird', 'Monkey'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Fish" artinya ikan. Ikan hidup di perairan sungai dan laut luas.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E13',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Apa bahasa Inggris dari hewan anjing yang setia menjaga rumah?',
        iconName: '🐶   🏠',
        options: ['🐶 Dog', '🐱 Cat', '🦆 Duck', '🐟 Fish'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Dog artinya anjing. Anjing dikenal sebagai hewan peliharaan yang setia.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E14',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka 10 dalam bahasa Inggris adalah...',
        iconName: '🔟',
        options: ['Seven (7)', 'Eight (8)', 'Nine (9)', 'Ten (10)'],
        correctIndex: 3,
        explanation: 'Tahukah kamu? Ten artinya sepuluh! Kita punya ten jari tangan!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E15',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Ketika hendak tidur di malam hari, ucapan salam yang tepat adalah...',
        iconName: '🌙   🛏️',
        options: ['Good Morning', 'Good Night', 'Good Afternoon', 'Goodbye'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Good Night artinya Selamat Tidur / Selamat Malam.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E16',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Benda yang dipakai di punggung untuk membawa buku ke sekolah disebut...',
        iconName: '🎒',
        options: ['✏️ Pencil', '📏 Ruler', '📖 Book', '🎒 Bag'],
        correctIndex: 3,
        explanation: 'Tahukah kamu? Bag artinya tas ransel sekolah!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E17',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Buah pisang yang berwarna kuning dalam bahasa Inggris adalah...',
        iconName: '🍌',
        options: ['🍌 Banana', '🍎 Apple', '🍊 Orange', '🍇 Grape'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Banana artinya buah pisang yang manis dan kaya kalium!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E18',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bagian wajah yang kita gunakan untuk mencium aroma harum adalah...',
        iconName: '👃',
        options: ['Nose', 'Eye', 'Ear', 'Mouth'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Nose artinya hidung!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E19',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Panggilan sayang untuk Ayah dalam bahasa Inggris adalah...',
        iconName: '👨‍👧‍👦',
        options: ['Father', 'Mother', 'Sister', 'Baby'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Father artinya Ayah tercinta!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E20',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Warna daun pohon yang segar dalam bahasa Inggris adalah...',
        iconName: '🌿   🍃',
        options: ['🔴 Red', '🔵 Blue', '🟢 Green', '🟡 Yellow'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Green artinya warna hijau segar!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'E21',
        subject: 'Bahasa Inggris',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Hewan berbelalai panjang dan bertubuh besar "Elephant" artinya...',
        iconName: '🐘',
        options: ['🐘 Gajah', '🦁 Singa', '🐯 Harimau', '🦒 Jerapah'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Elephant artinya gajah, hewan darat terbesar di dunia!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P01',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Apa lambang negara Republik Indonesia?',
        iconName: '🦅',
        options: ['Burung Rajawali', 'Burung Garuda Pancasila', 'Harimau Sumatra', 'Banteng Merah'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Burung Garuda melambangkan kekuatan dan warna emas melambangkan kemuliaan bangsa.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P02',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Simbol Sila Pertama Pancasila pada perisai Garuda adalah...',
        iconName: '⭐',
        options: ['Rantai Baja', 'Bintang Emas', 'Pohon Beringin', 'Padi dan Kapas'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Simbol Sila Pertama adalah Bintang bersudut lima di perisai Garuda: Ketuhanan Yang Maha Esa!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P03',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Semboyan bangsa Indonesia "Bhinneka Tunggal Ika" memiliki arti...',
        options: ['Bersatu kita teguh bercerai kita runtuh', 'Berbeda-beda tetapi tetap satu jua', 'Maju terus pantang mundur', 'Adil makmur sejahtera'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Walaupun Indonesia punya ratusan suku dan bahasa, kita tetap satu keluarga Indonesia!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P04',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Contoh sikap tertib dan patuh aturan di rumah adalah...',
        options: ['Bermain gadget sampai larut malam', 'Merapikan tempat tidur sendiri setelah bangun', 'Meninggalkan piring kotor di meja', 'Berteriak saat memanggil orang tua'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Membantu ayah dan bunda merapikan kamar adalah tanda anak yang mandiri dan berbakti!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P05',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Dua warna bendera kebangsaan negara Indonesia pada gambar adalah...',
        iconName: '🇮🇩',
        options: ['Merah dan Biru', 'Merah dan Putih', 'Hijau dan Putih', 'Kuning dan Merah'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Merah melambangkan keberanian, dan Putih melambangkan kesucian hati.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P06',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Saat guru atau teman sedang berbicara di kelas, sikap kita yang baik adalah...',
        options: ['Bercanda sendiri', 'Mendengarkan dengan sopan', 'Tidur di meja', 'Berlari-lari'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Mendengarkan orang lain adalah cara menghargai dan menghormati sesama.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P07',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sebelum dan sesudah makan bersama keluarga, kebiasaan baik yang harus dilakukan adalah...',
        options: ['Bermain HP', 'Mencuci tangan dan berdoa', 'Menangis', 'Langsung tidur'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Mencuci tangan menjaga kita dari kuman, dan berdoa wujud syukur kepada Tuhan.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P08',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Simbol Sila Ketiga Pancasila "Persatuan Indonesia" adalah...',
        options: ['Bintang Emas', 'Rantai Emas', 'Pohon Beringin', 'Padi dan Kapas'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Pohon Beringin yang rindang melambangkan tempat berteduh seluruh rakyat Indonesia!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P09',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Lagu kebangsaan Republik Indonesia yang dinyanyikan saat upacara bendera adalah...',
        options: ['Halo-Halo Bandung', 'Indonesia Raya', 'Garuda Pancasila', 'Maju Tak Gentar'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Lagu Indonesia Raya diciptakan oleh Wage Rudolf Soepratman!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P10',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Contoh penerapan sikap tolong menolong terhadap teman di sekolah adalah...',
        options: ['Menertawakan teman yang jatuh', 'Membantu teman yang terjatuh dan membagikan bekal', 'Menyembunyikan pensil teman', 'Memilih-milih teman bermain'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Suka menolong teman membuat kita disayangi oleh semua orang.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P11',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Simbol Sila Kedua Pancasila "Kemanusiaan yang Adil dan Beradab" adalah...',
        options: ['Bintang Emas', 'Rantai Emas', 'Kepala Banteng', 'Padi dan Kapas'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Gelang rantai yang saling mengikat melambangkan hubungan antar manusia yang bersatu padu!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P12',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Menjaga kebersihan dan ketertiban lingkungan rumah merupakan tanggung jawab...',
        options: ['Ayah saja', 'Ibu saja', 'Seluruh anggota keluarga', 'Tetangga'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Kerjasama seluruh anggota keluarga membuat rumah menjadi nyaman dan bahagia.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P13',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Burung gagah yang menjadi lambang negara Republik Indonesia adalah...',
        iconName: '🦅   🇮🇩',
        options: ['Burung Merpati', 'Burung Garuda Pancasila', 'Burung Elang Jawa', 'Burung Cenderawasih'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Burung Garuda Pancasila melambangkan kebesaran dan kekuatan bangsa Indonesia!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P14',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sila Pertama Pancasila "Ketuhanan Yang Maha Esa" dilambangkan dengan simbol...',
        iconName: '⭐',
        options: ['Bintang Emas', 'Rantai Emas', 'Pohon Beringin', 'Padi dan Kapas'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Bintang emas bersudut lima adalah lambang sila pertama Pancasila.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P15',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Dua warna bendera kebangsaan negara Indonesia adalah...',
        iconName: '🇮🇩   🚩',
        options: ['Merah dan Biru', 'Merah dan Putih', 'Kuning dan Hijau', 'Putih dan Biru'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Merah artinya berani dan Putih artinya suci!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P16',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sebelum berangkat ke sekolah, hal baik yang harus kita lakukan kepada Orang Tua adalah...',
        iconName: '👨‍👩‍👦   🎒',
        options: ['Langsung lari pergi', 'Berpamitan dan mencium tangan Orang Tua', 'Menangis keras', 'Mengunci pintu'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Berpamitan dan memohon doa restu Ayah dan Bunda adalah akhlak mulia anak berbakti!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P17',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sikap terpuji ketika kita melihat teman terjatuh di halaman sekolah adalah...',
        iconName: '🤝   ❤️',
        options: ['Menertawakannya', 'Membantunya berdiri dan menolongnya', 'Meninggalkannya pergi', 'Menyalahkannya'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Suka tolong-menolong membuat kita disayangi teman dan guru di sekolah!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P18',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sila Kedua Pancasila berbunyi "Kemanusiaan yang adil dan beradab" dilambangkan oleh...',
        options: ['Bintang Emas', 'Rantai Emas', 'Kepala Banteng', 'Pohon Beringin'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Rantai emas melambangkan ikatan persaudaraan yang kokoh antar manusia!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P19',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Sila Kelima Pancasila "Keadilan sosial bagi seluruh rakyat Indonesia" dilambangkan oleh...',
        iconName: '🌾',
        options: ['Pohon Beringin', 'Kepala Banteng', 'Padi dan Kapas', 'Bintang Emas'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Padi melambangkan pangan dan kapas melambangkan sandang/pakaian untuk kemakmuran!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P20',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Sila Keempat Pancasila "Kerakyatan yang dipimpin oleh hikmat kebijaksanaan..." dilambangkan oleh...',
        options: ['Bintang Emas', 'Rantai Emas', 'Pohon Beringin', 'Kepala Banteng'],
        correctIndex: 3,
        explanation: 'Tahukah kamu? Kepala Banteng melambangkan musyawarah dan gotong royong!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'P21',
        subject: 'Pendidikan Kewarganegaraan',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sikap kita terhadap teman yang berbeda suku daerah dan agama adalah...',
        options: ['Menjauhinya', 'Saling menghormati dan hidup rukun', 'Mengolok-oloknya', 'Tidak mau berteman'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Menghormati perbedaan membuat suasana kelas menjadi damai dan bersatu!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A01',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka 1 (Satu) dalam Bahasa Arab disebut...',
        iconName: '1️⃣',
        options: ['Wahidun (واحد)', 'Itsnani (اثنان)', 'Tsalatsatun (ثلاثة)', 'Arba\'atun (أربعة)'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Angka Arab: 1 = Wahid (واحد), 2 = Itsnan (اثنان), 3 = Tsalatsah (ثلاثة).',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A02',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bahasa Arab dari sosok "Ayah" tercinta pada gambar adalah...',
        iconName: '👨‍👧‍👦',
        options: ['Ummun (أُمٌّ)', 'Abun (أَبٌ)', 'Akhi (أَخِي)', 'Ukhti (أُخْتِي)'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Abun" artinya Ayah, dan "Ummun" artinya Ibu. Doakan orang tua selalu ya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A03',
        subject: 'Bahasa Arab',
        targetAgeMin: 6,
        targetAgeMax: 10,
        questionText: 'Apa arti kata "Baitun" (بَيْتٌ) pada gambar berikut dalam Bahasa Indonesia?',
        iconName: '🏡',
        options: ['🏫 Sekolah', '🕌 Masjid', '🏡 Rumah', '🌳 Taman'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? "Baitun" artinya Rumah. Rumah adalah tempat berkumpul yang penuh cinta dan berkah.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A04',
        subject: 'Bahasa Arab',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Ucapan terima kasih dalam Bahasa Arab adalah...',
        options: ['Afwan (عفواً)', 'Syukran (شكراً)', 'Ahlan wa Sahlan', 'Na\'am (نعم)'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Jika seseorang berbuat baik, katakan "Syukran" atau "Jazakallahu Khairan".',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A05',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Bahasa Arab dari sosok "Ibu" tercinta pada gambar adalah...',
        iconName: '👩‍👧‍👦',
        options: ['Abun (أَبٌ)', 'Ummun (أُمٌّ)', 'Jaddun (جَدٌّ)', 'Ammun (عَمٌّ)'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Surga berada di bawah telapak kaki Ibu (Ummun).',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A06',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka 2 (Dua) dalam Bahasa Arab disebut...',
        iconName: '2️⃣',
        options: ['Wahidun (1)', 'Itsnani (2)', 'Khamsatun (5)', 'Sittatun (6)'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? 1 = Wahid, 2 = Itsnan, 3 = Tsalatsah.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A07',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Kata "Masjidun" (مَسْجِدٌ) pada gambar artinya tempat untuk...',
        iconName: '🕌',
        options: ['⚽ Bermain bola', '🕌 Sholat dan Beribadah', '👗 Belanja pakaian', '🛏️ Tidur nyenyak'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Masjid adalah rumah Allah yang suci dan penuh kedamaian.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A08',
        subject: 'Bahasa Arab',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: '"Buku" bacaan dalam Bahasa Arab disebut...',
        options: ['Qolamun', 'Kitabun (كِتَابٌ)', 'Baitun', 'Babun'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Kitabun" artinya buku. Menuntut ilmu itu wajib bagi setiap anak!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A09',
        subject: 'Bahasa Arab',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Alat tulis pulpen atau pena dalam Bahasa Arab disebut...',
        options: ['Qolamun (قَلَمٌ)', 'Babun', 'Faslun', 'Maktabun'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? "Qolamun" artinya pena untuk menulis kebaikan.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A10',
        subject: 'Bahasa Arab',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: '"Pintu" rumah dalam Bahasa Arab disebut...',
        options: ['Babun (بَابٌ)', 'Baitun', 'Nafidzatun', 'Syari\'un'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? "Babun" artinya pintu. Ketuk pintu dan ucapkan salam sebelum masuk!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A11',
        subject: 'Bahasa Arab',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Ucapan salam selamat datang dalam Bahasa Arab adalah...',
        options: ['Ma\'as salamah', 'Ahlan wa Sahlan (أهلاً وسهلاً)', 'Syukran', 'Afwan'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? "Ahlan wa Sahlan" diucapkan untuk menyambut tamu dengan ramah.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A12',
        subject: 'Bahasa Arab',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Angka 3 (Tiga) dalam Bahasa Arab disebut...',
        options: ['Wahidun (1)', 'Itsnani (2)', 'Tsalatsatun (3)', 'Sab\'atun (7)'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Tsalatsah berarti tiga!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A13',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Berapakah jumlah Rukun Islam yang wajib kita ketahui dan amalkan?',
        iconName: '🕌   🖐️',
        options: ['3 perkara', '4 perkara', '5 perkara', '6 perkara'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Rukun Islam ada 5: Syahadat, Sholat, Zakat, Puasa, dan Haji bagi yang mampu!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A14',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sholat fardhu 2 rakaat yang dikerjakan pada pagi hari sebelum matahari terbit adalah sholat...',
        iconName: '🌅   🕌',
        options: ['Sholat Subuh', 'Sholat Dzuhur', 'Sholat Ashar', 'Sholat Isya'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Sholat Subuh dikerjakan 2 rakaat di pagi hari yang berkah!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A15',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sebelum memulai makan, minum, atau belajar, ucapan basmalah yang kita baca adalah...',
        iconName: '🤲   ✨',
        options: ['Alhamdulillah', 'Bismillahir rahmanir rahim', 'Allahu Akbar', 'Subhanallah'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Membaca Bismillah mendatangkan perlindungan dan keberkahan dari Allah SWT!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A16',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka Satu (1) dalam bahasa Arab disebut...',
        iconName: '1️⃣   ☝️',
        options: ['Wahidun (واحِدٌ)', 'Itsnani (اِثْنَانِ)', 'Tsalatsatun (ثَلَاثَةٌ)', 'Arba\'atun (أَرْبَعَةٌ)'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Wahidun artinya satu! Wahidun satu, itsnani dua, tsalatsatun tiga!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A17',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka Dua (2) dalam bahasa Arab disebut...',
        iconName: '2️⃣   ✌️',
        options: ['Wahidun (1)', 'Itsnani (2)', 'Khamsatun (5)', 'Sittatun (6)'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Itsnani artinya dua! Kita punya itsnani (dua) mata dan telinga!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A18',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sebutan sayang untuk Ayah dalam bahasa Arab adalah...',
        iconName: '👨‍👧‍👦   ❤️',
        options: ['Ummi (أُمِّي)', 'Abi (أَبِي)', 'Akhi (أَخِي)', 'Ukhti (أُخْتِي)'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Abi artinya Ayahku tercinta, dan Ummi artinya Ibuku tercinta!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A19',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Sebutan sayang untuk Saudara Laki-laki dalam bahasa Arab adalah...',
        options: ['Ummi (Ibu)', 'Abi (Ayah)', 'Akhi (Saudara Laki-laki)', 'Ukhti (Saudari Perempuan)'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Akhi artinya saudaraku laki-laki, dan Ukhti artinya saudariku perempuan!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A20',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Angka Empat (4) dalam bahasa Arab disebut...',
        iconName: '4️⃣',
        options: ['Wahidun (1)', 'Itsnani (2)', 'Tsalatsatun (3)', 'Arba\'atun (4)'],
        correctIndex: 3,
        explanation: 'Tahukah kamu? Arba\'atun artinya empat!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'A21',
        subject: 'Bahasa Arab',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Ucapan rasa syukur kepada Allah setelah selesai beraktivitas atau makan adalah...',
        iconName: '🤲',
        options: ['Alhamdulillah (Segala Puji Bagi Allah)', 'Astagfirullah', 'Innalillahi', 'Bismillah'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Mengucapkan Alhamdulillah adalah tanda anak yang pandai bersyukur!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S01',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bagian tubuh yang kita gunakan untuk melihat pemandangan indah adalah...',
        iconName: '👀',
        options: ['Telinga', 'Mata', 'Hidung', 'Lidah'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Mata manusia bisa membedakan sekitar 10 juta warna berbeda di dunia!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S02',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Planet pada gambar yang menjadi tempat tinggal kita manusia bernama...',
        iconName: '🪐   🌍   ☀️',
        options: ['Mars', 'Bumi (Earth)', 'Jupiter', 'Saturnus'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Planet Bumi tampak berwarna biru dari luar angkasa karena 70% permukaannya adalah air!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S03',
        subject: 'Science',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Air yang dipanaskan sampai mendidih akan berubah wujud menjadi...',
        iconName: '💧   ➡️   ♨️',
        options: ['Es batu padat', 'Uap air (gas)', 'Minyak cair', 'Batu karang'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Perubahan dari cair menjadi gas saat dipanaskan disebut penguapan (evaporasi)!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S04',
        subject: 'Science',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Gaya tarik yang menyebabkan benda yang jatuh selalu mengarah ke tanah disebut...',
        iconName: '🍎   ⬇️   🌍',
        options: ['Gaya Magnet', 'Gaya Gravitasi', 'Gaya Gesek', 'Gaya Listrik'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Gravitasi ditemukan saat Sir Isaac Newton melihat apel jatuh dari pohonnya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S05',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Panca indra yang kita gunakan untuk mencium harumnya bunga dan masakan Bunda adalah...',
        iconName: '👃   🌸',
        options: ['Mata', 'Hidung', 'Lidah', 'Kulit'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Hidung memiliki jutaan reseptor penciuman yang sangat peka!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S06',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Bagian tubuh yang kita gunakan untuk mendengar suara musik dan panggilan Ayah adalah...',
        iconName: '👂   🎵',
        options: ['Telinga', 'Mata', 'Mulut', 'Kaki'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Telinga kita juga membantu menjaga keseimbangan tubuh saat kita melompat!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S07',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Benda langit yang bersinar indah dan menerangi malam hari adalah...',
        options: ['Matahari', 'Bulan dan Bintang', 'Awan hitam', 'Pelangi'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Bulan memantulkan cahaya dari matahari sehingga tampak bersinar di malam hari.',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S08',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Es batu dingin jika diletakkan di tempat panas akan berubah menjadi air. Proses ini disebut...',
        options: ['Mencair', 'Membeku', 'Menguap', 'Menyublim'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Panas matahari dapat mengubah es padat menjadi air cair!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S09',
        subject: 'Science',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Rangka tulang dan otot di dalam tubuh manusia berguna untuk...',
        options: ['Membuat tubuh lemas', 'Membantu kita berdiri tegak, bergerak, dan berlari', 'Menyimpan makanan', 'Melihat cahaya'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Tubuh anak-anak memiliki sekitar 300 tulang yang kuat!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S10',
        subject: 'Science',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Pelangi dengan 7 warna indah di langit terbentuk dari pembiasan cahaya matahari oleh...',
        options: ['Debu jalanan', 'Butiran air hujan', 'Asap kendaraan', 'Awan tebal'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Warna pelangi disingkat Me-Ji-Ku-Hi-Bi-Ni-U (Merah sampai Ungu)!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S11',
        subject: 'Science',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Planet raksasa terbesar di dalam tata surya kita adalah...',
        options: ['Merkurius', 'Bumi', 'Jupiter', 'Mars'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Jupiter begitu besar sehingga bisa memuat lebih dari 1.300 planet sebesar Bumi di dalamnya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S12',
        subject: 'Science',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Benda yang dapat ditarik kuat oleh magnet biasanya terbuat dari bahan...',
        options: ['Kayu jati', 'Besi atau Logam', 'Karet gelang', 'Plastik'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Magnet memiliki kutub utara dan selatan yang saling tarik-menarik!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S13',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Air putih yang ada di dalam gelas termasuk ke dalam wujud...',
        iconName: '🥛',
        options: ['Benda Padat', 'Benda Cair', 'Benda Gas', 'Benda Keras'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Benda cair bentuknya selalu mengikuti wadah atau tempatnya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S14',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Batu, pensil, dan meja belajar termasuk ke dalam kelompok wujud...',
        iconName: '🪨   ✏️',
        options: ['Benda Padat', 'Benda Cair', 'Benda Gas', 'Benda Uap'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Benda padat memiliki bentuk yang tetap dan tidak mudah berubah!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S15',
        subject: 'Science',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Udara yang kita hirup saat bernapas termasuk ke dalam kelompok wujud...',
        iconName: '💨',
        options: ['Benda Padat', 'Benda Cair', 'Benda Gas', 'Benda Beku'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Benda gas tidak dapat kita genggam tetapi dapat kita rasakan hembusannya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S16',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Lidah pada mulut manusia berfungsi sebagai panca indra untuk...',
        iconName: '👅',
        options: ['Melihat warna', 'Mengecap rasa manis, asin, dan pahit', 'Mendengar bunyi', 'Mencium bau harum'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Bintik-bintik kecil di lidah disebut papila yang merasakan lezatnya makanan!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S17',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Kulit tubuh kita berfungsi sebagai panca indra untuk...',
        iconName: '✋',
        options: ['Peraba suhu panas dan dingin', 'Penglihatan benda', 'Penciuman aroma', 'Pendengaran suara'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Kulit melindungi seluruh tubuh kita dan merasakan sentuhan halus serta kasar!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S18',
        subject: 'Science',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Saat air dimasukkan ke dalam freezer kulkas, air akan berubah menjadi es batu. Proses ini disebut...',
        iconName: '🧊',
        options: ['Mencair', 'Membeku', 'Menguap', 'Menyublim'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Pembekuan terjadi ketika cairan didinginkan hingga suhu 0 derajat Celsius!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S19',
        subject: 'Science',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Matahari terbit di sebelah timur dan tenggelam di sebelah barat karena peristiwa...',
        iconName: '🌍   🔄',
        options: ['Bumi berputar pada porosnya (Rotasi)', 'Bumi berhenti bergerak', 'Matahari mengecil', 'Bulan membesar'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Perputaran Bumi pada porosnya disebut Rotasi Bumi, menyebabkan terjadinya siang dan malam!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S20',
        subject: 'Science',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bayangan tubuh kita di tanah saat siang hari terjadi karena cahaya matahari...',
        options: ['Terhalang oleh tubuh kita', 'Menembus kaca', 'Mati lampu', 'Hilang tertiup angin'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Cahaya merambat lurus, jika terhalang benda padat maka terbentuklah bayangan!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'S21',
        subject: 'Science',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Benda yang tidak dapat ditarik oleh magnet adalah...',
        options: ['Paku besi', 'Klip kertas logam', 'Penghapus karet', 'Jarum jahit'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Magnet hanya menarik benda-benda berbahan logam tertentu seperti besi dan baja!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I01',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Bagian tumbuhan pada gambar yang berfungsi menyerap air dan mineral dari dalam tanah adalah...',
        iconName: '🌱   🌳',
        options: ['🍃 Daun', '🌸 Bunga', '🌱 Akar', '🪵 Batang'],
        correctIndex: 2,
        explanation: 'Tahukah kamu? Akar juga mencengkeram tanah agar pohon tidak mudah roboh saat ditiup angin kencang!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I02',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Hewan pemakan rumput dan tumbuhan (herbivora) pada gambar adalah...',
        iconName: '🐄   🌿',
        options: ['🦁 Singa', '🐄 Sapi', '🐅 Harimau', '🐊 Buaya'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Sapi memiliki 4 ruang lambung untuk mencerna rumput-rumputan dengan sangat baik!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I03',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Sumber energi terbesar dan utama bagi seluruh kehidupan di muka Bumi adalah...',
        iconName: '☀️   🌍',
        options: ['🪨 Batu bara', '☀️ Matahari', '🕯️ Lilin', '🔋 Baterai'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Cahaya matahari membutuhkan waktu sekitar 8 menit untuk sampai ke Bumi!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I04',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Hewan amfibi yang hidup di dua alam (air dan darat) serta suka melompat adalah...',
        iconName: '🐸   🌊   🌴',
        options: ['🐸 Katak', '🐱 Kucing', '🐴 Kuda', '🦅 Elang'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Katak bermula dari telur yang menetas menjadi kecebong di dalam air sebelum menjadi katak dewasa!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I05',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 7,
        questionText: 'Bagian daun tumbuhan yang berwarna hijau berfungsi untuk memasak makanan dengan bantuan sinar matahari melalui proses...',
        options: ['Fotosintesis', 'Pencernaan', 'Perbanyakan', 'Pengguguran'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Daun memiliki zat hijau daun (klorofil) untuk membuat makanan bagi seluruh pohon!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I06',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Hewan berkaki empat yang menghasilkan susu segar dan bergizi untuk kita minum adalah...',
        options: ['Ayam', 'Sapi', 'Bebek', 'Burung'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Susu sapi kaya akan kalsium untuk pertumbuhan tulang dan gigi anak yang kuat!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I07',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Alat pernapasan ikan yang memungkinkannya bernapas di dalam air adalah...',
        options: ['Paru-paru', 'Insang', 'Kulit', 'Hidung'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Insang menyaring oksigen langsung dari air yang mengalir melewati mulutnya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I08',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Kupu-kupu yang bersayap indah bermula dari kepompong dan sebelum itu berupa...',
        options: ['Ulat', 'Cacing', 'Semut', 'Kecoa'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Perubahan dari ulat menjadi kupu-kupu disebut metamorfosis sempurna!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I09',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 6,
        targetAgeMax: 9,
        questionText: 'Burung dapat terbang melayang di angkasa karena memiliki...',
        options: ['Sayap dan bulu ringan', 'Kaki yang panjang', 'Telinga yang lebar', 'Ekor yang berat'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Tulang burung berongga dan ringan sehingga memudahkan mereka mengepakkan sayap!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I10',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Hewan pemakan daging seperti singa dan harimau disebut kelompok hewan...',
        options: ['Herbivora', 'Karnivora', 'Insektivora', 'Omnivora'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Hewan karnivora memiliki gigi taring yang tajam dan kuat untuk mencabik mangsa!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I11',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Bagian tanaman yang indah berwarna-warni dan harum untuk menarik lebah dan kupu-kupu adalah...',
        options: ['Bunga', 'Akar', 'Duri', 'Biji'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Lebah membantu penyerbukan bunga saat mengambil nektar madu!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I12',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 7,
        targetAgeMax: 10,
        questionText: 'Gas yang dihasilkan tumbuhan dan sangat dibutuhkan manusia dan hewan saat bernapas adalah...',
        options: ['Asap kotor', 'Oksigen (O2)', 'Karbon monoksida', 'Gas elpiji'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Menanam pohon di sekitar rumah membuat udara terasa lebih sejuk dan kaya oksigen!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I13',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Panca indra yang kita gunakan untuk mencium wangi harumnya bunga adalah...',
        iconName: '👃   🌸',
        options: ['👀 Mata', '👃 Hidung', '👂 Telinga', '👅 Lidah'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Hidung memiliki saraf penciuman untuk membedakan bau wangi dan bau sedap masakan!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I14',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Panca indra pada kepala yang berfungsi untuk mendengar suara musik merdu adalah...',
        iconName: '👂   🎵',
        options: ['👂 Telinga', '👃 Hidung', '👄 Mulut', '🖐️ Tangan'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Telinga kita dapat menangkap getaran gelombang bunyi di udara!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I15',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Benda langit yang bersinar sangat terang dan menghangatkan bumi di siang hari adalah...',
        iconName: '☀️   🌤️',
        options: ['🌙 Bulan', '☀️ Matahari', '🌟 Bintang', '🪐 Planet'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Sinar matahari pagi sangat kaya vitamin D untuk kekuatan tulang kita!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I16',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Agar gigi kita bersih putih, terbebas dari kuman, dan tidak berlubang, kita harus rajin...',
        iconName: '🪥   🦷',
        options: ['Makan permen manis terus menerus', 'Menggosok gigi dengan sikat dan pasta gigi', 'Minum air es sebelum tidur', 'Tidur malam tanpa berkumur'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Sikat gigi minimal dua kali sehari, setelah sarapan dan sebelum tidur malam!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I17',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Makanan hewan kelinci lucu yang berwarna oranye dan kaya vitamin A untuk mata adalah...',
        iconName: '🐰   🥕',
        options: ['🍌 Pisang', '🥕 Wortel', '🌶️ Cabai', '🥔 Kentang'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Wortel kaya vitamin A yang membuat mata kita jernih dan sehat!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I18',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Tetesan air yang turun dari awan di langit saat cuaca mendung disebut...',
        iconName: '🌧️   ☔',
        options: ['🌪️ Angin', '🌧️ Hujan', '⚡ Petir', '🌈 Pelangi'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Hujan memberi air segar bagi sungai, sawah, dan tanaman hijau!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I19',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Hewan yang bergerak dengan cara melata menggunakan otot perutnya adalah...',
        iconName: '🐍',
        options: ['🐍 Ular', '🐰 Kelinci', '🐎 Kuda', '🦜 Burung'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Ular tidak memiliki kaki, ia melata menggunakan kelenturan otot perutnya!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I20',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Lingkungan rumah yang bersih dan sehat bebas dari...',
        options: ['Udara yang sejuk', 'Tumpukan sampah dan sarang nyamuk', 'Pepohonan rindang', 'Air selokan yang mengalir lancar'],
        correctIndex: 1,
        explanation: 'Tahukah kamu? Rumah yang bersih dari sampah membuat keluarga sehat dan terbebas dari penyakit!',
        createdBy: 'SYSTEM',
      ),
      QuestionModel(
        id: 'I21',
        subject: 'Ilmu Pengetahuan Alam',
        targetAgeMin: 5,
        targetAgeMax: 8,
        questionText: 'Menu makanan bergizi seimbang "4 Sehat 5 Sempurna" ditutup dengan minuman pelengkap yang sehat yaitu...',
        iconName: '🥛',
        options: ['🥛 Susu', '🧃 Sirup manis', '☕ Kopi hitam', '🥤 Minuman bersoda'],
        correctIndex: 0,
        explanation: 'Tahukah kamu? Susu kaya kalsium dan protein yang sangat baik untuk pertumbuhan tubuh anak!',
        createdBy: 'SYSTEM',
      ),
    ];
  }
}
