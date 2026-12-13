import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/question_model.dart';
import '../models/user_model.dart';

/// Service for interacting with Cloud Firestore (users, children, and public/private questions).
class FirestoreService {
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _usersRef => _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _questionsRef => _db.collection('questions');

  // ================= USERS & CHILDREN =================

  Future<void> saveUserProfile(UserModel user) async {
    final data = user.toMap();
    // Do not persist parent passwords in Firestore; Firebase Auth manages them.
    if (user.isOrangTua) {
      data.remove('password');
    }
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _usersRef.doc(user.id).set(data, SetOptions(merge: true));
  }

  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await _usersRef.doc(uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserModel.fromMap({...doc.data()!, 'id': doc.id});
  }

  Future<List<UserModel>> getChildrenByParent(String parentUid) async {
    final snap = await _usersRef
        .where('role', isEqualTo: 'Anak')
        .where('idOrtu1', isEqualTo: parentUid)
        .get();
    return snap.docs.map((d) => UserModel.fromMap({...d.data(), 'id': d.id})).toList();
  }

  Future<UserModel?> authenticateChildOnline(String username, String password) async {
    final normalized = username.trim().toLowerCase();
    final snap = await _usersRef
        .where('role', isEqualTo: 'Anak')
        .where('usernameLower', isEqualTo: normalized)
        .limit(1)
        .get();

    if (snap.docs.isEmpty) return null;
    final doc = snap.docs.first;
    final user = UserModel.fromMap({...doc.data(), 'id': doc.id});
    if (user.password == password) {
      return user;
    }
    return null;
  }

  Future<void> saveChildProfile(UserModel child, {required String parentUid}) async {
    final data = child.copyWith(idOrtu1: parentUid, role: 'Anak').toMap();
    data['usernameLower'] = child.username.trim().toLowerCase();
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _usersRef.doc(child.id).set(data, SetOptions(merge: true));
  }

  Future<void> deleteUserProfile(String userId) async {
    await _usersRef.doc(userId).delete();
  }

  Future<void> setChildAntiUninstallLock(String childId, bool locked) async {
    await _usersRef.doc(childId).set({
      'antiUninstallLocked': locked,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<UserModel?> streamUserProfile(String userId) {
    return _usersRef.doc(userId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return UserModel.fromMap({...doc.data()!, 'id': doc.id});
    });
  }

  // ================= QUESTIONS (PUBLIC & PRIVATE FLAGGING) =================

  /// Seeds default public questions if none exist yet in Firestore.
  Future<void> seedPublicQuestionsIfEmpty(List<QuestionModel> defaultQuestions) async {
    final existing = await _questionsRef
        .where('visibility', isEqualTo: 'public')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) return;

    final batch = _db.batch();
    for (final q in defaultQuestions) {
      final docRef = _questionsRef.doc(q.id);
      batch.set(docRef, {
        ...q.copyWith(createdBy: 'SYSTEM', visibility: 'public').toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  /// Returns all public questions plus private questions owned by [parentUid].
  Future<List<QuestionModel>> getQuestionsForParent(String parentUid) async {
    final publicSnap = await _questionsRef
        .where('visibility', isEqualTo: 'public')
        .get();

    final privateSnap = await _questionsRef
        .where('visibility', isEqualTo: 'private')
        .where('createdBy', isEqualTo: parentUid)
        .get();

    final privateList = privateSnap.docs
        .map((d) => QuestionModel.fromMap({...d.data(), 'id': d.id}))
        .toList();
    final publicList = publicSnap.docs
        .map((d) => QuestionModel.fromMap({...d.data(), 'id': d.id}))
        .toList();

    return [...privateList, ...publicList];
  }

  /// Real-time stream of private questions owned by [parentUid].
  Stream<List<QuestionModel>> streamPrivateQuestions(String parentUid) {
    return _questionsRef
        .where('visibility', isEqualTo: 'private')
        .where('createdBy', isEqualTo: parentUid)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => QuestionModel.fromMap({...d.data(), 'id': d.id}))
            .toList());
  }

  /// Returns age-appropriate public questions plus private questions from [parentUid].
  Future<List<QuestionModel>> getQuestionsForChild({
    required int childAge,
    String? parentUid,
  }) async {
    final publicSnap = await _questionsRef
        .where('visibility', isEqualTo: 'public')
        .get();

    final List<QuestionModel> result = [];
    for (final d in publicSnap.docs) {
      final q = QuestionModel.fromMap({...d.data(), 'id': d.id});
      if (childAge >= q.targetAgeMin && childAge <= q.targetAgeMax) {
        result.add(q);
      }
    }

    if (parentUid != null && parentUid.isNotEmpty) {
      final privateSnap = await _questionsRef
          .where('visibility', isEqualTo: 'private')
          .where('createdBy', isEqualTo: parentUid)
          .get();

      for (final d in privateSnap.docs) {
        final q = QuestionModel.fromMap({...d.data(), 'id': d.id});
        if (childAge >= q.targetAgeMin && childAge <= q.targetAgeMax) {
          result.add(q);
        }
      }
    }

    return result;
  }

  Future<void> addQuestion(QuestionModel question) async {
    await _questionsRef.doc(question.id).set({
      ...question.toMap(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateQuestion(QuestionModel question) async {
    await _questionsRef.doc(question.id).set({
      ...question.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> deleteQuestion(String questionId) async {
    await _questionsRef.doc(questionId).delete();
  }
}
