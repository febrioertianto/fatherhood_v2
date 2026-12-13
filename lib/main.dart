import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'models/user_model.dart';
import 'models/settings_model.dart';
import 'services/storage_service.dart';
import 'services/mdm_service.dart';
import 'theme/app_theme.dart';
import 'screens/auth/login_screen.dart';
import 'screens/child/child_dashboard_screen.dart';
import 'screens/child/quiz_interceptor_screen.dart';
import 'screens/parent/parent_main_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
bool isQuizInterceptorOpen = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
  } catch (e) {
    debugPrint('[Main] Firebase.initializeApp error: $e');
  }
  MdmService.initialize();

  final storage = StorageService();
  await storage.init();
  final currentUser = await storage.getCurrentUser();

  // Listen for native MDM screen time expired events
  MdmService.onScreenTimeExpired.listen((_) async {
    if (isQuizInterceptorOpen) return; // Strict guard: do not push duplicate or reload quiz
    final user = await storage.getCurrentUser();
    if (user != null && user.isAnak && !isQuizInterceptorOpen) {
      final settings = await storage.getSettings();
      if (SettingsModel.isTodayFreeSpace(settings.scheduleFreeSpaceDays)) {
        debugPrint('[Main] ScreenTimeExpired ignored: today is scheduled Free Space day.');
        return;
      }

      // Verify device is actually locked or remaining seconds is <= 0!
      final isLocked = await storage.isDeviceLocked(user.username);
      final remainingSecs = await MdmService.getRemainingSeconds();
      if (!isLocked && remainingSecs > 0) {
        debugPrint('[Main] ScreenTimeExpired ignored: playtime active ($remainingSecs s) and device not locked.');
        return;
      }

      isQuizInterceptorOpen = true;
      await storage.setDeviceLocked(user.username, true);
      await storage.setRemainingSeconds(user.username, 0);

      navigatorKey.currentState?.push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => QuizInterceptorScreen(
            childUser: user,
            onQuizPassed: ([int? grantedDurationSeconds]) async {
              isQuizInterceptorOpen = false;
              if (navigatorKey.currentState?.canPop() ?? false) {
                navigatorKey.currentState?.pop();
              }
              final settings = await storage.getSettings();
              final durationSeconds = grantedDurationSeconds ?? (settings.intervalMinutes * 60);
              await storage.setRemainingSeconds(user.username, durationSeconds);
              await storage.setDeviceLocked(user.username, false);
              await MdmService.unlockDevice(durationSeconds);
            },
          ),
        ),
      ).then((_) {
        isQuizInterceptorOpen = false;
      });
    }
  });

  runApp(FatherhoodApp(initialUser: currentUser));
}

class FatherhoodApp extends StatelessWidget {
  final UserModel? initialUser;

  const FatherhoodApp({super.key, this.initialUser});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Fatherhood',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _resolveHomeScreen(),
    );
  }

  Widget _resolveHomeScreen() {
    if (initialUser == null) {
      return const LoginScreen();
    }
    if (initialUser!.isAnak) {
      return ChildDashboardScreen(user: initialUser!);
    }
    return ParentMainScreen(user: initialUser!);
  }
}
