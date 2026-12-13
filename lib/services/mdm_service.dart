import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Dart-to-Native bridge for Fatherhood MDM Screen Time & Device Lock Service.
class MdmService {
  static const MethodChannel _channel = MethodChannel('com.fewproduction.fatherhood/mdm');

  static final StreamController<void> _screenTimeExpiredController =
      StreamController<void>.broadcast();
  static final StreamController<void> _openFreeSpaceController =
      StreamController<void>.broadcast();
  static final StreamController<int> _deviceUnlockedController =
      StreamController<int>.broadcast();

  static Stream<void> get onScreenTimeExpired => _screenTimeExpiredController.stream;
  static Stream<void> get onOpenFreeSpace => _openFreeSpaceController.stream;
  static Stream<int> get onDeviceUnlocked => _deviceUnlockedController.stream;

  static bool _initialized = false;

  /// Initializes the MethodChannel handler to receive native events
  static void initialize() {
    if (_initialized) return;
    _initialized = true;

    _channel.setMethodCallHandler((call) async {
      debugPrint('[MdmService Native Event] ${call.method}');
      switch (call.method) {
        case 'onScreenTimeExpired':
          _screenTimeExpiredController.add(null);
          break;
        case 'onOpenFreeSpace':
          _openFreeSpaceController.add(null);
          break;
      }
    });
  }

  /// Checks whether Android "Display over other apps" (SYSTEM_ALERT_WINDOW) is granted
  static Future<bool> checkOverlayPermission() async {
    try {
      final bool? granted = await _channel.invokeMethod<bool>('checkOverlayPermission');
      return granted ?? true;
    } catch (e) {
      debugPrint('[MdmService Error] checkOverlayPermission: $e');
      return true;
    }
  }

  /// Opens Android Settings screen: "Display over other apps" for Fatherhood
  static Future<void> requestOverlayPermission() async {
    try {
      await _channel.invokeMethod('requestOverlayPermission');
    } catch (e) {
      debugPrint('[MdmService Error] requestOverlayPermission: $e');
    }
  }

  /// Starts the Android native Foreground Service running with ongoing notification
  static Future<void> startService({
    required String childUsername,
    required int remainingSeconds,
  }) async {
    try {
      await _channel.invokeMethod('startMdmService', {
        'username': childUsername,
        'remainingSeconds': remainingSeconds,
      });
    } catch (e) {
      debugPrint('[MdmService Error] startService: $e');
    }
  }

  /// Stops the Foreground Service (e.g. when logging out or switching to parent)
  static Future<void> stopService() async {
    try {
      await _channel.invokeMethod('stopMdmService');
    } catch (e) {
      debugPrint('[MdmService Error] stopService: $e');
    }
  }

  /// Periodically updates the remaining seconds in native service
  static Future<void> updateRemainingSeconds(int seconds) async {
    try {
      await _channel.invokeMethod('updateRemainingSeconds', {
        'remainingSeconds': seconds,
      });
    } catch (e) {
      debugPrint('[MdmService Error] updateRemainingSeconds: $e');
    }
  }

  /// Informs native service whether the quiz is actively open on screen
  static Future<void> setQuizActive(bool active) async {
    try {
      await _channel.invokeMethod('setQuizActive', {
        'active': active,
      });
    } catch (e) {
      debugPrint('[MdmService Error] setQuizActive: $e');
    }
  }

  /// Informs native service whether today is a scheduled Free Space day (FS1)
  static Future<void> setScheduledFreeSpace(bool active) async {
    try {
      await _channel.invokeMethod('setScheduledFreeSpace', {
        'active': active,
      });
    } catch (e) {
      debugPrint('[MdmService Error] setScheduledFreeSpace: $e');
    }
  }

  /// Locks device immediately and brings Fatherhood to front
  static Future<void> lockDeviceNow() async {
    try {
      await _channel.invokeMethod('lockDeviceNow');
    } catch (e) {
      debugPrint('[MdmService Error] lockDeviceNow: $e');
    }
  }

  /// Unlocks the device and sets new screen time interval (e.g. 30 * 60)
  static Future<void> unlockDevice(int remainingSeconds) async {
    try {
      await _channel.invokeMethod('unlockDevice', {
        'remainingSeconds': remainingSeconds,
      });
      _deviceUnlockedController.add(remainingSeconds);
    } catch (e) {
      debugPrint('[MdmService Error] unlockDevice: $e');
    }
  }

  /// Gets remaining active session seconds from native service
  static Future<int> getRemainingSeconds() async {
    try {
      final int? secs = await _channel.invokeMethod<int>('getRemainingSeconds');
      return secs ?? (60 * 60);
    } catch (e) {
      return 60 * 60;
    }
  }

  /// Checks if device is locked natively
  static Future<bool> isDeviceLocked() async {
    try {
      final bool? locked = await _channel.invokeMethod<bool>('isDeviceLocked');
      return locked ?? false;
    } catch (e) {
      return false;
    }
  }

  /// Brings MainActivity to the front
  static Future<void> bringAppToFront() async {
    try {
      await _channel.invokeMethod('bringAppToFront');
    } catch (e) {
      debugPrint('[MdmService Error] bringAppToFront: $e');
    }
  }

  // ================= ANTI-UNINSTALL PROTECTION =================

  static Future<bool> isDeviceAdminActive() async {
    try {
      final bool? active = await _channel.invokeMethod<bool>('isDeviceAdminActive');
      return active ?? false;
    } catch (e) {
      debugPrint('[MdmService Error] isDeviceAdminActive: $e');
      return false;
    }
  }

  static Future<void> requestDeviceAdmin() async {
    try {
      await _channel.invokeMethod('requestDeviceAdmin');
    } catch (e) {
      debugPrint('[MdmService Error] requestDeviceAdmin: $e');
    }
  }

  static Future<void> disableDeviceAdmin() async {
    try {
      await _channel.invokeMethod('disableDeviceAdmin');
    } catch (e) {
      debugPrint('[MdmService Error] disableDeviceAdmin: $e');
    }
  }

  static Future<bool> isAccessibilityServiceEnabled() async {
    try {
      final bool? enabled =
          await _channel.invokeMethod<bool>('isAccessibilityServiceEnabled');
      return enabled ?? false;
    } catch (e) {
      debugPrint('[MdmService Error] isAccessibilityServiceEnabled: $e');
      return false;
    }
  }

  static Future<void> requestAccessibilityPermission() async {
    try {
      await _channel.invokeMethod('requestAccessibilityPermission');
    } catch (e) {
      debugPrint('[MdmService Error] requestAccessibilityPermission: $e');
    }
  }

  static Future<void> setAntiUninstallEnabled(bool enabled) async {
    try {
      await _channel.invokeMethod('setAntiUninstallEnabled', {
        'enabled': enabled,
      });
    } catch (e) {
      debugPrint('[MdmService Error] setAntiUninstallEnabled: $e');
    }
  }
}
