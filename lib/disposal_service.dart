import 'dart:async';
import 'dart:convert';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'user_service.dart';

/// Service to monitor ESP32 disposal logs and award points automatically
class DisposalService {
  static final DisposalService _instance = DisposalService._internal();
  factory DisposalService() => _instance;
  DisposalService._internal();

  final _database = FirebaseDatabase.instance;
  final _firestore = FirebaseFirestore.instance;
  final _userService = UserService();

  // Track active scan sessions: binId -> userId
  final Map<String, String> _activeSessions = {};

  // Track processed disposals to prevent duplicates
  final Set<String> _processedDisposals = {};

  /// Start a scan session - called when user scans QR code
  void startScanSession(String binId, String userId) {
    _activeSessions[binId] = userId;

    // Session expires after 2 minutes
    Future.delayed(const Duration(minutes: 2), () {
      if (_activeSessions[binId] == userId) {
        _activeSessions.remove(binId);
      }
    });
  }

  /// End a scan session - called when disposal is confirmed or cancelled
  void endScanSession(String binId) {
    _activeSessions.remove(binId);
  }

  /// Listen to disposal logs from ESP32 and award points
  void startListening() {
    final disposalLogsRef = _database.ref('disposal_logs');

    disposalLogsRef.onChildAdded.listen((event) async {
      final data = event.snapshot.value as Map<Object?, Object?>?;
      if (data == null) return;

      final key = event.snapshot.key;
      if (key == null || _processedDisposals.contains(key)) return;

      _processedDisposals.add(key);

      try {
        final binId = data['binId']?.toString() ?? '';
        final timestamp = data['timestamp']?.toString() ?? '';
        final type = data['type']?.toString() ?? 'auto_detected';
        final status = data['status']?.toString() ?? '';

        if (status != 'confirmed') {
          return;
        }

        // Check if there's an active session for this bin
        final userId = _activeSessions[binId];
        if (userId == null) {
          return;
        }

        // Award points
        await _awardDisposalPoints(userId, binId, type);

        // Log to Firestore for history
        await _logDisposalToFirestore(userId, binId, type);

        // End the session
        endScanSession(binId);
      } catch (e) {
        // Error handled silently
      }
    });
  }

  /// Award points to user for disposal
  Future<void> _awardDisposalPoints(
    String userId,
    String binId,
    String type,
  ) async {
    const int points = 15;

    // Award points through UserService
    await _userService.addPoints(userId, points, reason: 'Recycled at $binId');
  }

  /// Log disposal to Firestore for history and analytics
  Future<void> _logDisposalToFirestore(
    String userId,
    String binId,
    String type,
  ) async {
    await _firestore.collection('disposals').add({
      'userId': userId,
      'binId': binId,
      'itemType': type,
      'type': type,
      'timestamp': FieldValue.serverTimestamp(),
      'source': 'esp32_sensor',
      'points': 15,
    });
  }

  /// Get real-time bin status using HTTP polling (more reliable than SDK)
  Stream<Map<String, dynamic>> getBinStatus(String binId) async* {
    // Emit initial checking state
    yield {'status': 'checking', 'isOnline': false};

    // Then poll every 2 seconds
    while (true) {
      yield await _fetchBinStatusHttp(binId);
      await Future.delayed(const Duration(seconds: 2));
    }
  }

  // Track heartbeat counters to detect if ESP32 is actively sending
  final Map<String, int> _lastHeartbeatCounter = {};

  /// Fetch bin status via HTTP (same approach as OPEN command)
  Future<Map<String, dynamic>> _fetchBinStatusHttp(String binId) async {
    try {
      // Fetch status and heartbeat counter
      final statusUrl =
          'https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/bins/$binId/status.json';
      final heartbeatUrl =
          'https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/bins/$binId/heartbeat.json';

      debugPrint('🔍 Fetching status from: $statusUrl');

      // Fetch both status and heartbeat in parallel
      final responses = await Future.wait([
        http.get(Uri.parse(statusUrl)).timeout(const Duration(seconds: 5)),
        http.get(Uri.parse(heartbeatUrl)).timeout(const Duration(seconds: 5)),
      ]);

      final statusResponse = responses[0];
      final heartbeatResponse = responses[1];

      debugPrint(
        '📥 Status: ${statusResponse.statusCode} - ${statusResponse.body}',
      );
      debugPrint(
        '📥 Heartbeat: ${heartbeatResponse.statusCode} - ${heartbeatResponse.body}',
      );

      if (statusResponse.statusCode == 200) {
        final statusBody = statusResponse.body.trim().replaceAll('"', '');

        // Check if heartbeat counter has changed (ESP32 is actively sending)
        bool isActive = false;
        if (heartbeatResponse.statusCode == 200) {
          final heartbeatBody = heartbeatResponse.body.trim();
          final currentCounter = int.tryParse(heartbeatBody) ?? 0;
          final lastCounter = _lastHeartbeatCounter[binId] ?? 0;

          // If counter changed, ESP32 is active
          if (currentCounter != lastCounter && currentCounter > 0) {
            isActive = true;
            debugPrint(
              '✅ Heartbeat changed: $lastCounter → $currentCounter (ESP32 is ACTIVE)',
            );
          } else {
            debugPrint(
              '⚠️ Heartbeat unchanged: $currentCounter (ESP32 may be OFFLINE)',
            );
          }

          // Store current counter for next comparison
          _lastHeartbeatCounter[binId] = currentCounter;
        }

        if (statusBody.isNotEmpty && statusBody != 'null' && isActive) {
          debugPrint('✅ Bin $binId is ONLINE with status: $statusBody');
          return {'status': statusBody, 'isOnline': true};
        }
      }

      debugPrint('❌ Bin $binId is OFFLINE (no active heartbeat)');
      return {'status': 'offline', 'isOnline': false};
    } catch (e) {
      debugPrint('❌ Error fetching bin status: $e');
      return {'status': 'error', 'isOnline': false};
    }
  }

  /// Check if bin is online (has updated status recently)
  Future<bool> isBinOnline(String binId) async {
    try {
      final statusRef = _database.ref('bins/$binId/status');
      final snapshot = await statusRef.get();

      if (!snapshot.exists) return false;

      final value = snapshot.value;
      if (value is Map) {
        final lastUpdate = value['lastUpdate']?.toString();
        if (lastUpdate != null) {
          final updateTime = int.tryParse(lastUpdate) ?? 0;
          final currentTime = DateTime.now().millisecondsSinceEpoch;

          // Consider online if updated within last 30 seconds
          return (currentTime - updateTime) < 30000;
        }
      }

      // If we got any data, consider it online
      return true;
    } catch (e) {
      return false;
    }
  }
}
