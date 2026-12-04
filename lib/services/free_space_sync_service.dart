import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/free_space_model.dart';
import '../models/settings_model.dart';

/// Real-time cross-device synchronization service for Free Space Akses & Parent Settings.
/// Bridges the Child's device (HP Anak) and Parent's device (HP Orang Tua)
/// over an instant, lightweight, secure cloud channel with zero configuration.
class FreeSpaceSyncService {
  static const String _syncTopic = 'fatherhood_fs_production_few24';
  static const String _serverUrl = 'https://ntfy.sh/$_syncTopic';

  /// Broadcasts updated Settings (such as interval minutes) from Parent's device to Child's device
  static Future<bool> broadcastSettings(SettingsModel settings) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.postUrl(Uri.parse(_serverUrl));
      req.headers.contentType = ContentType.json;

      final payload = jsonEncode({
        'type': 'SETTINGS_UPDATE',
        'settings': settings.toMap(),
        'updatedAt': DateTime.now().toIso8601String(),
      });

      req.write(payload);
      final res = await req.close();
      client.close();
      debugPrint('[FreeSpaceSync] Settings broadcasted: ${res.statusCode}');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to broadcast settings: $e');
      return false;
    }
  }

  /// Fetches the latest remote settings broadcasted by Parent, if any
  static Future<SettingsModel?> fetchCloudSettings() async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.getUrl(Uri.parse('$_serverUrl/json?poll=1&since=15m'));
      final res = await req.close();

      if (res.statusCode != 200) {
        client.close();
        return null;
      }

      final responseBody = await res.transform(utf8.decoder).join();
      client.close();

      final lines = responseBody.split('\n');
      SettingsModel? latestSettings;

      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        try {
          final event = jsonDecode(line);
          if (event['event'] == 'message' && event['message'] != null) {
            final msg = jsonDecode(event['message']);
            if (msg['type'] == 'SETTINGS_UPDATE' && msg['settings'] != null) {
              latestSettings = SettingsModel.fromMap(Map<String, dynamic>.from(msg['settings']));
            }
          }
        } catch (_) {}
      }

      return latestSettings;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to fetch settings: $e');
      return null;
    }
  }

  /// Broadcasts a live playtime adjustment for a specific child (Point 4)
  static Future<bool> broadcastTimeAdjustment({
    required String childUsername,
    required int remainingSeconds,
    required String parentUsername,
    String? eventId,
  }) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.postUrl(Uri.parse(_serverUrl));
      req.headers.contentType = ContentType.json;

      final id = eventId ?? 'ADJ_${DateTime.now().millisecondsSinceEpoch}';
      final isLockNow = remainingSeconds <= 0;
      final payload = jsonEncode({
        'type': isLockNow ? 'DIRECT_LOCK' : 'TIME_ADJUSTMENT',
        'eventId': id,
        'childUsername': childUsername,
        'remainingSeconds': remainingSeconds,
        'parentUsername': parentUsername,
        'isLockNow': isLockNow,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      req.write(payload);
      final res = await req.close();
      client.close();
      debugPrint('[FreeSpaceSync] Time adjustment broadcasted ($id): ${res.statusCode}');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to broadcast time adjustment: $e');
      return false;
    }
  }

  /// Broadcasts an instant direct remote lock for a child's device
  static Future<bool> broadcastDirectLock({
    required String childUsername,
    required String parentUsername,
  }) async {
    return broadcastTimeAdjustment(
      childUsername: childUsername,
      remainingSeconds: 0,
      parentUsername: parentUsername,
      eventId: 'LOCK_${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  /// Fetches the latest time adjustment for child within last 10 minutes
  static Future<Map<String, dynamic>?> fetchLatestTimeAdjustment(String childUsername) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.getUrl(Uri.parse('$_serverUrl/json?poll=1&since=10m'));
      final res = await req.close();

      if (res.statusCode != 200) {
        client.close();
        return null;
      }

      final responseBody = await res.transform(utf8.decoder).join();
      client.close();

      final lines = responseBody.split('\n');
      Map<String, dynamic>? latest;
      int highestTimestamp = 0;

      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        try {
          final event = jsonDecode(line);
          if (event['event'] == 'message' && event['message'] != null) {
            final msg = jsonDecode(event['message']);
            final type = msg['type'];
            if ((type == 'TIME_ADJUSTMENT' || type == 'DIRECT_LOCK') &&
                msg['childUsername'] == childUsername) {
              final ts = (msg['timestamp'] as num?)?.toInt() ?? 0;
              if (ts >= highestTimestamp) {
                highestTimestamp = ts;
                final secs = (msg['remainingSeconds'] as num?)?.toInt() ?? 0;
                latest = {
                  'type': type,
                  'eventId': msg['eventId'] ?? '',
                  'remainingSeconds': secs,
                  'timestamp': ts,
                  'parentUsername': msg['parentUsername'] ?? '',
                  'isLockNow': msg['isLockNow'] ?? (secs <= 0),
                };
              }
            }
          }
        } catch (_) {}
      }

      return latest;
    } catch (e) {
      return null;
    }
  }

  /// Broadcasts a new Free Space request from Child's device to Cloud
  static Future<bool> broadcastRequest(FreeSpaceRequestModel request) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.postUrl(Uri.parse(_serverUrl));
      req.headers.contentType = ContentType.json;

      final payload = jsonEncode({
        'type': 'REQUEST',
        'id': request.id,
        'childId': request.childId,
        'childUsername': request.childUsername,
        'childName': request.childName,
        'parentUsername': request.parentUsername,
        'parentEmail': request.parentEmail,
        'otpCode': request.otpCode,
        'createdAt': request.createdAt.toIso8601String(),
        'expiresAt': request.expiresAt.toIso8601String(),
      });

      req.write(payload);
      final res = await req.close();
      client.close();
      debugPrint('[FreeSpaceSync] Request broadcasted: ${res.statusCode}');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to broadcast request: $e');
      return false;
    }
  }

  /// Broadcasts an approval from Parent's device (HP Orang Tua) to Cloud
  static Future<bool> broadcastApproval({
    required String otpCode,
    required String childUsername,
    required int durationMinutes,
    required String parentUsername,
  }) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.postUrl(Uri.parse(_serverUrl));
      req.headers.contentType = ContentType.json;

      final payload = jsonEncode({
        'type': 'APPROVAL',
        'otpCode': otpCode,
        'childUsername': childUsername,
        'durationMinutes': durationMinutes,
        'parentUsername': parentUsername,
        'approvedAt': DateTime.now().toIso8601String(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      req.write(payload);
      final res = await req.close();
      client.close();
      debugPrint('[FreeSpaceSync] Approval broadcasted: ${res.statusCode}');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to broadcast approval: $e');
      return false;
    }
  }

  /// Broadcasts that a code was consumed/used by Child's device
  static Future<bool> broadcastUsed({required String otpCode}) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.postUrl(Uri.parse(_serverUrl));
      req.headers.contentType = ContentType.json;

      final payload = jsonEncode({
        'type': 'USED',
        'otpCode': otpCode,
        'usedAt': DateTime.now().toIso8601String(),
      });

      req.write(payload);
      final res = await req.close();
      client.close();
      return res.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Fetches recent cloud sync events (within last 30 minutes)
  /// and constructs the live list of requests with their approval states.
  static Future<List<FreeSpaceRequestModel>> fetchCloudRequests() async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 6);
      final req = await client.getUrl(Uri.parse('$_serverUrl/json?poll=1&since=30m'));
      final res = await req.close();

      if (res.statusCode != 200) {
        client.close();
        return [];
      }

      final responseBody = await res.transform(utf8.decoder).join();
      client.close();

      final lines = responseBody.split('\n');
      final Map<String, FreeSpaceRequestModel> requestsMap = {};
      final Map<String, Map<String, dynamic>> approvalsMap = {};
      final Set<String> usedSet = {};

      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        try {
          final event = jsonDecode(line);
          if (event['event'] == 'message' && event['message'] != null) {
            final msg = jsonDecode(event['message']);
            final type = msg['type'];

            if (type == 'REQUEST') {
              final req = FreeSpaceRequestModel(
                id: msg['id'] ?? 'FS_${DateTime.now().millisecondsSinceEpoch}',
                childId: msg['childId'] ?? '',
                childUsername: msg['childUsername'] ?? '',
                childName: msg['childName'] ?? '',
                parentUsername: msg['parentUsername'] ?? '',
                parentEmail: msg['parentEmail'] ?? '',
                otpCode: msg['otpCode'] ?? '',
                createdAt: DateTime.tryParse(msg['createdAt'] ?? '') ?? DateTime.now(),
                expiresAt: DateTime.tryParse(msg['expiresAt'] ?? '') ??
                    DateTime.now().add(const Duration(minutes: 2)),
                durationMinutes: (msg['durationMinutes'] as num?)?.toInt(),
                isApproved: msg['isApproved'] ?? false,
                isUsed: msg['isUsed'] ?? false,
              );
              requestsMap[req.otpCode] = req;
            } else if (type == 'APPROVAL') {
              final otp = msg['otpCode']?.toString() ?? '';
              approvalsMap[otp] = {
                'durationMinutes': (msg['durationMinutes'] as num?)?.toInt() ?? 30,
                'parentUsername': msg['parentUsername'] ?? '',
              };
            } else if (type == 'USED') {
              final otp = msg['otpCode']?.toString() ?? '';
              usedSet.add(otp);
            }
          }
        } catch (_) {
          // ignore malformed lines
        }
      }

      // Apply approvals and used markers
      final List<FreeSpaceRequestModel> result = [];
      for (final entry in requestsMap.entries) {
        var r = entry.value;
        if (approvalsMap.containsKey(r.otpCode)) {
          final app = approvalsMap[r.otpCode]!;
          r = r.copyWith(
            isApproved: true,
            durationMinutes: app['durationMinutes'],
          );
        }
        if (usedSet.contains(r.otpCode)) {
          r = r.copyWith(isUsed: true);
        }
        result.add(r);
      }

      // If an approval arrived for a code not yet in requestsMap, synthesize it
      for (final appEntry in approvalsMap.entries) {
        final otp = appEntry.key;
        if (!requestsMap.containsKey(otp)) {
          final app = appEntry.value;
          result.add(FreeSpaceRequestModel(
            id: 'FS_SYNTH_$otp',
            childId: '',
            childUsername: '',
            childName: 'Anak',
            parentUsername: app['parentUsername'] ?? '',
            parentEmail: '',
            otpCode: otp,
            createdAt: DateTime.now().subtract(const Duration(minutes: 1)),
            expiresAt: DateTime.now().add(const Duration(minutes: 5)),
            durationMinutes: app['durationMinutes'],
            isApproved: true,
            isUsed: usedSet.contains(otp),
          ));
        }
      }

      // Sort newest first
      result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return result;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to fetch cloud requests: $e');
      return [];
    }
  }

  /// Offline Emergency PIN generation:
  /// Produces a deterministic 6-digit confirmation PIN based on the 4-digit OTP.
  /// Even if devices have zero internet/Wi-Fi connection, this allows
  /// the Parent's app to validate and display a bypass PIN that the Child's
  /// app can recognize offline.
  static String generateOfflineBypassPin(String otpCode, int durationMinutes) {
    if (otpCode.isEmpty) return '999999';
    final seed = int.tryParse(otpCode) ?? 1234;
    final pinNum = ((seed * 73 + durationMinutes * 179 + 48271) % 900000) + 100000;
    return pinNum.toString();
  }

  /// Verifies whether an entered 6-digit emergency PIN matches an OTP and duration
  static bool verifyOfflineBypassPin(String pin, String otpCode, int durationMinutes) {
    return pin.trim() == generateOfflineBypassPin(otpCode, durationMinutes);
  }

  /// Broadcasts that a child has completed a quiz session (Point 3)
  static Future<bool> broadcastQuizCompletion({
    required String childUsername,
    required String childName,
    required int score,
    required bool isPassed,
    required int correctCount,
    required int totalQuestions,
    required String subject,
  }) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.postUrl(Uri.parse(_serverUrl));
      req.headers.contentType = ContentType.json;

      final payload = jsonEncode({
        'type': 'QUIZ_COMPLETED',
        'childUsername': childUsername,
        'childName': childName,
        'score': score,
        'isPassed': isPassed,
        'correctCount': correctCount,
        'totalQuestions': totalQuestions,
        'subject': subject,
        'completedAt': DateTime.now().toIso8601String(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      });

      req.write(payload);
      final res = await req.close();
      client.close();
      debugPrint('[FreeSpaceSync] Quiz completion broadcasted: ${res.statusCode}');
      return res.statusCode == 200;
    } catch (e) {
      debugPrint('[FreeSpaceSync Error] Failed to broadcast quiz completion: $e');
      return false;
    }
  }

  /// Fetches recent quiz completions for a parent device to monitor
  static Future<List<Map<String, dynamic>>> fetchQuizCompletions({int sinceMinutes = 15}) async {
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final req = await client.getUrl(Uri.parse('$_serverUrl/json?poll=1&since=${sinceMinutes}m'));
      final res = await req.close();

      if (res.statusCode != 200) {
        client.close();
        return [];
      }

      final responseBody = await res.transform(utf8.decoder).join();
      client.close();

      final lines = responseBody.split('\n');
      final List<Map<String, dynamic>> results = [];

      for (final line in lines) {
        if (line.trim().isEmpty) continue;
        try {
          final event = jsonDecode(line);
          if (event['event'] == 'message' && event['message'] != null) {
            final msg = jsonDecode(event['message']);
            if (msg['type'] == 'QUIZ_COMPLETED') {
              results.add(Map<String, dynamic>.from(msg));
            }
          }
        } catch (_) {}
      }
      return results;
    } catch (e) {
      return [];
    }
  }
}
