import 'package:cloud_firestore/cloud_firestore.dart';

class UserService {
  final _db = FirebaseFirestore.instance;

  /// Returns the current month key in UTC as YYYY-MM (e.g., 2025-11)
  String _currentMonthKey() {
    final now = DateTime.now().toUtc();
    final m = now.month.toString().padLeft(2, '0');
    return '${now.year}-$m';
  }

  // Ensures a users/{uid} profile exists with a unique numeric idNumber.
  Future<void> ensureProfile({
    required String uid,
    required String email,
    String? name,
    String? phone,
  }) async {
    final userRef = _db.collection('users').doc(uid);
    await _db.runTransaction((txn) async {
      final userSnap = await txn.get(userRef);
      int? idNumber;
      String? existingRole;
      String monthKey = _currentMonthKey();

      if (userSnap.exists) {
        final data = userSnap.data() as Map<String, dynamic>;
        idNumber = data['idNumber'] as int?;
        existingRole = data['role'] as String?; // Preserve existing role
      }

      if (idNumber == null) {
        final counterRef = _db.collection('counters').doc('users');
        final counterSnap = await txn.get(counterRef);
        int nextId = 100001; // starting number
        if (counterSnap.exists) {
          nextId = (counterSnap.data()?['nextId'] as int?) ?? nextId;
        }
        // Reserve current nextId for this user and increment for next user
        txn.set(counterRef, {'nextId': nextId + 1}, SetOptions(merge: true));
        idNumber = nextId;
      }

      final profile = <String, dynamic>{
        'email': email,
        if (name != null && name.isNotEmpty) 'name': name,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        'idNumber': idNumber,
        // Only set role for new users, preserve existing role for existing users
        if (existingRole == null) 'role': 'user',
        'createdAt': FieldValue.serverTimestamp(),
      };

      // Initialize points to 0 for new users (monthly and total)
      if (!userSnap.exists) {
        profile['points'] = 0; // monthly points (legacy compatible)
        profile['pointsMonthly'] = 0;
        profile['pointsTotal'] = 0;
        profile['pointsMonthKey'] = monthKey;
      } else {
        // Backfill fields if missing
        final data = userSnap.data() as Map<String, dynamic>;
        if (!data.containsKey('points')) profile['points'] = 0;
        if (!data.containsKey('pointsMonthly')) {
          profile['pointsMonthly'] = data['points'] ?? 0;
        }
        if (!data.containsKey('pointsTotal')) {
          profile['pointsTotal'] = data['points'] ?? 0;
        }
        if (!data.containsKey('pointsMonthKey')) {
          profile['pointsMonthKey'] = monthKey;
        }
      }

      txn.set(userRef, profile, SetOptions(merge: true));
    });
  }

  Future<Map<String, dynamic>?> getProfile(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    return snap.data();
  }

  /// Award points to user for a disposal
  Future<void> addPoints(String uid, int points, {String? reason}) async {
    final userRef = _db.collection('users').doc(uid);
    final monthKey = _currentMonthKey();

    await _db.runTransaction((txn) async {
      final snap = await txn.get(userRef);
      final Map<String, dynamic> data = Map<String, dynamic>.from(
        snap.data() ?? <String, dynamic>{},
      );

      // Check if user is suspended
      final status = data['status'] as String?;
      if (status == 'suspended') {
        throw Exception('User is suspended and cannot earn points');
      }

      final storedKey = data['pointsMonthKey'] as String?;
      int currentMonthly =
          (data['pointsMonthly'] as int?) ?? (data['points'] as int? ?? 0);
      int currentTotal =
          (data['pointsTotal'] as int?) ?? (data['points'] as int? ?? 0);

      // Reset monthly if month key changed
      if (storedKey == null || storedKey != monthKey) {
        currentMonthly = 0;
      }

      final newMonthly = currentMonthly + points;
      final newTotal = currentTotal + points;

      txn.set(userRef, {
        'points': newMonthly, // keep legacy field as current month points
        'pointsMonthly': newMonthly,
        'pointsTotal': newTotal,
        'pointsMonthKey': monthKey,
      }, SetOptions(merge: true));

      // Append point history entry
      txn.set(userRef.collection('pointHistory').doc(), {
        'points': points,
        'reason': reason ?? 'Disposal',
        'timestamp': FieldValue.serverTimestamp(),
        'monthKey': monthKey,
      });
    });
  }

  /// Get current points balance
  Future<int> getPoints(String uid) async {
    // Return monthly points (reset each month)
    final snap = await _db.collection('users').doc(uid).get();
    final data = snap.data();
    if (data == null) return 0;

    final monthKey = _currentMonthKey();
    final storedKey = data['pointsMonthKey'] as String?;
    if (storedKey != null && storedKey != monthKey) {
      // Consider this a stale month: do not mutate here, just report 0
      return 0;
    }
    return data['pointsMonthly'] as int? ?? data['points'] as int? ?? 0;
  }

  /// Get all-time total points (never resets)
  Future<int> getTotalPoints(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    return snap.data()?['pointsTotal'] as int? ??
        (snap.data()?['points'] as int? ?? 0);
  }

  /// Ensure a user's monthly points are reset if the month has changed.
  Future<void> ensureMonthlyReset(String uid) async {
    final userRef = _db.collection('users').doc(uid);
    final monthKey = _currentMonthKey();
    await _db.runTransaction((txn) async {
      final snap = await txn.get(userRef);
      final Map<String, dynamic>? data = snap.data();
      if (data == null) return;
      final storedKey = data['pointsMonthKey'] as String?;
      if (storedKey == null || storedKey != monthKey) {
        txn.set(userRef, {
          'points': 0,
          'pointsMonthly': 0,
          'pointsMonthKey': monthKey,
        }, SetOptions(merge: true));
      }
    });
  }
}
