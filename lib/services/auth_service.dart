import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';
import 'firestore_service.dart';
import 'storage_service.dart';

/// Authentication service bridging Firebase Auth (for parents), Firestore, and local StorageService.
class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirestoreService _firestore = FirestoreService();
  final StorageService _storage = StorageService();

  User? get currentFirebaseUser => _auth.currentUser;

  /// Registers a new parent account using email & password, sends verification email,
  /// and creates the parent profile in Firestore.
  Future<UserModel> registerParentWithEmail({
    required String nama,
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    final cleanNama = nama.trim();

    final credential = await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final fbUser = credential.user;
    if (fbUser == null) {
      throw Exception('Gagal membuat akun Firebase.');
    }

    await fbUser.updateDisplayName(cleanNama);
    if (!fbUser.emailVerified) {
      await fbUser.sendEmailVerification();
    }

    final username = cleanEmail.split('@').first;
    final parentUser = UserModel(
      id: fbUser.uid,
      nama: cleanNama,
      username: username,
      email: cleanEmail,
      role: 'Orang Tua',
      password: '',
    );

    await _firestore.saveUserProfile(parentUser);
    await _storage.addUser(parentUser);
    await _storage.setCurrentUser(parentUser);

    return parentUser;
  }

  /// Logs in either a parent (via email + Firebase Auth) or a child/local user (via username).
  Future<UserModel?> loginWithEmailOrUsername(String identifier, String password) async {
    final trimmed = identifier.trim();

    if (trimmed.contains('@')) {
      final credential = await _auth.signInWithEmailAndPassword(
        email: trimmed,
        password: password,
      );
      final fbUser = credential.user;
      if (fbUser == null) return null;

      var profile = await _firestore.getUserProfile(fbUser.uid);
      profile ??= UserModel(
        id: fbUser.uid,
        nama: fbUser.displayName ?? trimmed.split('@').first,
        username: trimmed.split('@').first,
        email: fbUser.email ?? trimmed,
        role: 'Orang Tua',
        password: '',
      );
      await _firestore.saveUserProfile(profile);
      await _storage.addUser(profile);
      await _storage.setCurrentUser(profile);
      return profile;
    }

    // Child or offline/local username login: try Firestore online first, then local fallback.
    try {
      final onlineChild = await _firestore.authenticateChildOnline(trimmed, password);
      if (onlineChild != null) {
        await _storage.addUser(onlineChild);
        await _storage.setCurrentUser(onlineChild);
        return onlineChild;
      }
    } catch (_) {
      // Fallback to local storage when offline
    }

    final localUser = await _storage.authenticate(trimmed, password);
    if (localUser != null) {
      await _storage.setCurrentUser(localUser);
    }
    return localUser;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Signs in or registers a parent account using Google Sign-In.
  /// Returns null if the user cancels the Google picker.
  Future<UserModel?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential = await _auth.signInWithCredential(credential);
    final fbUser = userCredential.user;
    if (fbUser == null) {
      throw Exception('Gagal masuk dengan akun Google.');
    }

    final email = fbUser.email ?? googleUser.email;
    var profile = await _firestore.getUserProfile(fbUser.uid);
    profile ??= UserModel(
      id: fbUser.uid,
      nama: fbUser.displayName ?? googleUser.displayName ?? email.split('@').first,
      username: email.split('@').first,
      email: email,
      role: 'Orang Tua',
      password: '',
    );

    await _firestore.saveUserProfile(profile);
    await _storage.addUser(profile);
    await _storage.setCurrentUser(profile);
    return profile;
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    try {
      await _auth.signOut();
    } catch (_) {}
    await _storage.setCurrentUser(null);
  }

  /// Maps FirebaseAuthException codes to friendly Indonesian messages.
  static String friendlyErrorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'Email ini sudah terdaftar. Silakan masuk atau reset password.';
        case 'invalid-email':
          return 'Format alamat email tidak valid.';
        case 'weak-password':
          return 'Password terlalu lemah (minimal 6 karakter).';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'Email atau password salah. Silakan coba lagi.';
        case 'too-many-requests':
          return 'Terlalu banyak percobaan. Tunggu beberapa saat lalu coba lagi.';
        case 'network-request-failed':
          return 'Koneksi internet bermasalah. Periksa jaringan Anda.';
        default:
          return error.message ?? 'Autentikasi gagal (${error.code}).';
      }
    }
    return 'Terjadi kesalahan: $error';
  }
}
