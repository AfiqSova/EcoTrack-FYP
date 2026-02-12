import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'user_service.dart';
import 'dart:math';

class RewardsScreen extends StatefulWidget {
  const RewardsScreen({super.key});

  @override
  State<RewardsScreen> createState() => _RewardsScreenState();
}

class _RewardsScreenState extends State<RewardsScreen>
    with SingleTickerProviderStateMixin {
  late final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _historyStream() {
    debugPrint('🔍 _historyStream: uid = $_uid');
    return FirebaseFirestore.instance
        .collection('disposals')
        .where('userId', isEqualTo: _uid)
        .orderBy('timestamp', descending: true)
        .limit(50)
        .snapshots();
  }

  /// Stream-based stats from users collection (same as Home screen)
  Stream<Map<String, dynamic>> _statsStream() {
    if (_uid == null) {
      return Stream.value({
        'pointsMonthly': 0,
        'pointsTotal': 0,
        'totalDisposals': 0,
        'recyclableCount': 0,
      });
    }

    // Use users collection stream (same source as Home screen)
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .snapshots()
        .asyncMap((userDoc) async {
          final userData = userDoc.data() ?? {};
          final pointsMonthly =
              userData['pointsMonthly'] as int? ??
              userData['points'] as int? ??
              0;
          final pointsTotal = userData['pointsTotal'] as int? ?? pointsMonthly;

          // Get disposal count
          final disposalsSnap = await FirebaseFirestore.instance
              .collection('disposals')
              .where('userId', isEqualTo: _uid)
              .get();

          int recyclableCount = 0;
          for (var doc in disposalsSnap.docs) {
            if (doc.data()['itemType'] == 'recyclable') {
              recyclableCount++;
            }
          }

          debugPrint(
            '📊 Stats from users: monthly=$pointsMonthly, total=$pointsTotal, disposals=${disposalsSnap.size}',
          );

          return {
            'pointsMonthly': pointsMonthly,
            'pointsTotal': pointsTotal,
            'totalDisposals': disposalsSnap.size,
            'recyclableCount': recyclableCount,
          };
        });
  }

  Widget _buildHistoryTab() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _historyStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Disposal History',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              if (docs.isEmpty)
                Column(
                  children: [
                    Icon(Icons.history, color: Colors.grey.shade400, size: 48),
                    const SizedBox(height: 8),
                    Text(
                      'No disposals yet',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  ],
                )
              else
                ...List.generate(docs.length, (i) {
                  final d = docs[i].data();
                  final ts = (d['timestamp'] as Timestamp?);
                  final dt = ts?.toDate();
                  final when = dt != null
                      ? '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                      : 'Pending';
                  final itemType = d['itemType'] ?? 'unknown';
                  final binId = d['binId'] ?? '-';
                  final isRecyclable = itemType == 'recyclable';
                  final points = (d['points'] as num?)?.toInt() ?? 15;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: const Color(
                          0xFF2DD4BF,
                        ).withValues(alpha: 0.1),
                        child: Icon(
                          isRecyclable ? Icons.recycling : Icons.delete_outline,
                          color: const Color(0xFF2DD4BF),
                        ),
                      ),
                      title: Text(
                        'Bin $binId • ${itemType.replaceAll('-', ' ')}',
                      ),
                      subtitle: Text(when),
                      trailing: Text(
                        '+$points',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2DD4BF),
                        ),
                      ),
                    ),
                  );
                }),

              const SizedBox(height: 16),
              Text(
                'Redemption Proof (Voucher Codes)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              ),
              const SizedBox(height: 8),
              _buildRedemptionsSection(),
            ],
          );
        },
      ),
    );
  }

  Widget _buildRedemptionsSection() {
    if (_uid == null) {
      return const Text('Sign in to view redemptions');
    }
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('redemptions')
          .where('userId', isEqualTo: _uid)
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(8.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          // Fallback to legacy pointHistory records so prior redemptions still show
          return _buildLegacyRedemptions();
        }
        return Column(
          children: List.generate(docs.length, (i) {
            final d = docs[i].data();
            final code = d['voucherCode'] ?? '-';
            final rewardTitle = d['rewardTitle'] ?? 'Reward';
            final status = d['status'] ?? 'pending';
            final cost = d['pointsCost'] ?? 0;
            final ts = d['timestamp'] as Timestamp?;
            final dt = ts?.toDate();
            final when = dt != null
                ? '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                : 'Pending';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(
                    0xFF2DD4BF,
                  ).withValues(alpha: 0.1),
                  child: const Icon(
                    Icons.receipt_long,
                    color: Color(0xFF2DD4BF),
                  ),
                ),
                title: Text(rewardTitle),
                subtitle: Text(
                  'Voucher: $code\nStatus: ${status.toString().toUpperCase()}\n$when',
                ),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '-$cost pts',
                      style: const TextStyle(color: Colors.red),
                    ),
                    TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Voucher code copied'),
                            backgroundColor: Color(0xFF2DD4BF),
                          ),
                        );
                      },
                      child: const Text('Copy'),
                    ),
                  ],
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildLegacyRedemptions() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('pointHistory')
          .where('type', isEqualTo: 'redeemed')
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(8.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Text(
            'No redemptions yet',
            style: TextStyle(color: Colors.grey.shade500),
          );
        }

        return Column(
          children: List.generate(docs.length, (i) {
            final d = docs[i].data();
            final code = d['voucherCode'] ?? '-';
            final reason = d['reason'] ?? 'Redeemed reward';
            final points = d['points'] ?? 0;
            final ts = d['timestamp'] as Timestamp?;
            final dt = ts?.toDate();
            final when = dt != null
                ? '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}'
                : 'Pending';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(
                    0xFF2DD4BF,
                  ).withValues(alpha: 0.1),
                  child: const Icon(
                    Icons.receipt_long,
                    color: Color(0xFF2DD4BF),
                  ),
                ),
                title: Text(reason.toString()),
                subtitle: Text('Voucher: $code\n$when'),
                trailing: Text(
                  '$points pts',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildRewardsTab(Map<String, dynamic> stats) {
    final points = stats['pointsMonthly'] ?? stats['points'] ?? 0;
    final rewards = _getRewards(points);
    final achievements = _getAchievements(stats);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Achievements',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2DD4BF),
            ),
          ),
          const SizedBox(height: 12),
          ...achievements.map(
            (achievement) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: achievement['unlocked']
                      ? const Color(0xFF2DD4BF)
                      : Colors.grey.shade300,
                  child: Icon(
                    achievement['icon'],
                    color: achievement['unlocked'] ? Colors.white : Colors.grey,
                  ),
                ),
                title: Text(achievement['title']),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(achievement['description']),
                    const SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: achievement['progress'],
                      backgroundColor: Colors.grey.shade200,
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFF2DD4BF),
                      ),
                    ),
                  ],
                ),
                trailing: achievement['unlocked']
                    ? const Icon(Icons.check_circle, color: Color(0xFF2DD4BF))
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Redeem Rewards',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2DD4BF),
            ),
          ),
          const SizedBox(height: 12),
          ...rewards.map((reward) {
            final canAfford = points >= (reward['cost'] as int);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(
                    0xFF2DD4BF,
                  ).withValues(alpha: 0.1),
                  child: Icon(reward['icon'], color: const Color(0xFF2DD4BF)),
                ),
                title: Text(reward['title']),
                subtitle: Text(
                  '${reward['description']}\n${reward['cost']} points',
                ),
                isThreeLine: true,
                trailing: ElevatedButton(
                  onPressed: canAfford
                      ? () => _redeemReward(reward, points)
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2DD4BF),
                    disabledBackgroundColor: Colors.grey.shade300,
                  ),
                  child: const Text('Redeem'),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildLeaderboardTab() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: FutureBuilder<List<Map<String, dynamic>>>(
        key: ValueKey('leaderboard_${DateTime.now().millisecondsSinceEpoch}'),
        future: _getLeaderboard(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final leaderboard = snapshot.data ?? [];

          debugPrint(
            'Leaderboard widget: Displaying ${leaderboard.length} entries',
          );

          if (leaderboard.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.leaderboard,
                    color: Colors.grey.shade400,
                    size: 48,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No leaderboard data',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: leaderboard.length,
            itemBuilder: (context, i) {
              final entry = leaderboard[i];
              final isCurrentUser = entry['isCurrentUser'] as bool;
              return Card(
                color: isCurrentUser
                    ? const Color(0xFF2DD4BF).withOpacity(0.1)
                    : null,
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: i < 3
                        ? const Color(0xFF2DD4BF)
                        : Colors.grey.shade300,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        color: i < 3 ? Colors.white : Colors.grey,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Text(
                    entry['name'],
                    style: TextStyle(
                      fontWeight: isCurrentUser
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text('${entry['disposals']} disposals'),
                  trailing: Text(
                    '${entry['points']} pts',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2DD4BF),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<Map<String, dynamic>> _computeStats() async {
    final uid = _uid;

    debugPrint('🔍 _computeStats: uid = $uid');

    if (uid == null) {
      debugPrint('❌ No user logged in!');
      return {
        'pointsMonthly': 0,
        'pointsTotal': 0,
        'totalDisposals': 0,
        'recyclableCount': 0,
      };
    }

    try {
      await UserService().ensureMonthlyReset(uid);

      // Get disposal statistics - this is the source of truth for points
      final snap = await FirebaseFirestore.instance
          .collection('disposals')
          .where('userId', isEqualTo: uid)
          .get();

      int recyclableCount = 0;
      int totalCount = snap.size;
      int calculatedPointsTotal = 0;
      int calculatedPointsMonthly = 0;

      // Get current month for filtering
      final now = DateTime.now();
      final currentMonth = now.month;
      final currentYear = now.year;

      debugPrint('📥 Found $totalCount disposal records');

      for (var doc in snap.docs) {
        final data = doc.data();
        final points = (data['points'] as num?)?.toInt() ?? 10;
        calculatedPointsTotal += points;

        // Check if disposal is from current month
        final timestamp = data['timestamp'] as Timestamp?;
        if (timestamp != null) {
          final disposalDate = timestamp.toDate();
          if (disposalDate.month == currentMonth &&
              disposalDate.year == currentYear) {
            calculatedPointsMonthly += points;
          }
        }

        if (data['itemType'] == 'recyclable') {
          recyclableCount++;
        }
      }

      debugPrint(
        '✅ Calculated from history: monthly=$calculatedPointsMonthly, total=$calculatedPointsTotal',
      );

      // Also try to get stored points from user document
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      final userData = userDoc.data() ?? {};
      int storedMonthly =
          userData['pointsMonthly'] as int? ?? userData['points'] as int? ?? 0;
      int storedTotal = userData['pointsTotal'] as int? ?? 0;
      final bool pointsLocked = userData['pointsLocked'] == true;

      debugPrint(
        '📥 Stored in user doc: monthly=$storedMonthly, total=$storedTotal',
      );

      // If points are locked (admin reset), trust stored values and skip recalculation
      int finalMonthly;
      int finalTotal;
      if (pointsLocked) {
        finalMonthly = storedMonthly;
        finalTotal = storedTotal;
        debugPrint('🔒 pointsLocked=true -> keeping stored values');
      } else {
        // Use calculated values (more reliable) or stored values (whichever is higher)
        finalMonthly = calculatedPointsMonthly > storedMonthly
            ? calculatedPointsMonthly
            : storedMonthly;
        finalTotal = calculatedPointsTotal > storedTotal
            ? calculatedPointsTotal
            : storedTotal;

        // Update user document with calculated values if they're higher
        if (calculatedPointsTotal > storedTotal ||
            calculatedPointsMonthly > storedMonthly) {
          await FirebaseFirestore.instance.collection('users').doc(uid).set({
            'pointsMonthly': finalMonthly,
            'pointsTotal': finalTotal,
          }, SetOptions(merge: true));
          debugPrint('✅ Updated user doc with calculated points');
        }
      }

      return {
        'pointsMonthly': finalMonthly,
        'pointsTotal': finalTotal,
        'totalDisposals': totalCount,
        'recyclableCount': recyclableCount,
      };
    } catch (e) {
      debugPrint('❌ Error in _computeStats: $e');
      return {
        'pointsMonthly': 0,
        'pointsTotal': 0,
        'totalDisposals': 0,
        'recyclableCount': 0,
      };
    }
  }

  List<Map<String, dynamic>> _getAchievements(Map<String, dynamic> stats) {
    int total = stats['totalDisposals'] ?? 0;
    int recyclable = stats['recyclableCount'] ?? 0;

    return [
      {
        'title': 'First Step',
        'description': 'Complete your first disposal',
        'icon': Icons.eco,
        'unlocked': total >= 1,
        'progress': total >= 1 ? 1.0 : 0.0,
      },
      {
        'title': 'Eco Warrior',
        'description': 'Complete 10 disposals',
        'icon': Icons.military_tech,
        'unlocked': total >= 10,
        'progress': (total / 10).clamp(0.0, 1.0),
      },
      {
        'title': 'Recycle Champion',
        'description': 'Recycle 20 items',
        'icon': Icons.recycling,
        'unlocked': recyclable >= 20,
        'progress': (recyclable / 20).clamp(0.0, 1.0),
      },
      {
        'title': 'Planet Protector',
        'description': 'Complete 50 disposals',
        'icon': Icons.public,
        'unlocked': total >= 50,
        'progress': (total / 50).clamp(0.0, 1.0),
      },
    ];
  }

  List<Map<String, dynamic>> _getRewards(int points) {
    return [
      {
        'title': 'Coffee Voucher',
        'cost': 5,
        'icon': Icons.local_cafe,
        'description': 'Free coffee at campus cafe',
      },
      {
        'title': 'Eco Bag',
        'cost': 100,
        'icon': Icons.shopping_bag,
        'description': 'Reusable shopping bag',
      },
      {
        'title': 'Water Bottle',
        'cost': 200,
        'icon': Icons.water_drop,
        'description': 'Stainless steel water bottle',
      },
      {
        'title': 'Plant Kit',
        'cost': 300,
        'icon': Icons.local_florist,
        'description': 'Indoor plant starter kit',
      },
      {
        'title': 'Eco Badge',
        'cost': 500,
        'icon': Icons.stars,
        'description': 'Premium eco warrior badge',
      },
    ];
  }

  Future<List<Map<String, dynamic>>> _getLeaderboard() async {
    // Get all users with their actual points
    final usersSnap = await FirebaseFirestore.instance
        .collection('users')
        .get();

    debugPrint('Leaderboard: Found ${usersSnap.docs.length} users');

    List<Map<String, dynamic>> leaderboard = [];

    for (var userDoc in usersSnap.docs) {
      final userId = userDoc.id;
      final userData = userDoc.data();
      final userName = userData['name'] ?? 'Anonymous';
      final userRole = userData['role'] ?? 'user';

      // Skip admin accounts and users without proper names from leaderboard
      if (userRole == 'admin' ||
          userName == 'Anonymous' ||
          userData['name'] == null) {
        continue;
      }

      // Use pointsMonthly or points field, whichever exists
      final points =
          userData['pointsMonthly'] as int? ?? userData['points'] as int? ?? 0;

      // Get disposal count for display
      final disposalsSnap = await FirebaseFirestore.instance
          .collection('disposals')
          .where('userId', isEqualTo: userId)
          .get();

      debugPrint(
        'User $userName: $points points, ${disposalsSnap.size} disposals',
      );

      leaderboard.add({
        'userId': userId,
        'name': userName,
        'points': points,
        'disposals': disposalsSnap.size,
        'isCurrentUser': userId == _uid,
      });
    }

    // Sort by points descending
    leaderboard.sort(
      (a, b) => (b['points'] as int).compareTo(a['points'] as int),
    );

    debugPrint('Leaderboard: Returning ${leaderboard.length} entries');

    // Show all users, even with 0 points
    return leaderboard.take(10).toList();
  }

  String _generateVoucherCode() {
    final random = Random();
    final timestamp = DateTime.now().millisecondsSinceEpoch
        .toString()
        .substring(5);
    final randomPart = List.generate(4, (_) => random.nextInt(10)).join();
    return 'ECO-$timestamp-$randomPart';
  }

  void _showVoucherDialog(
    String voucherCode,
    String rewardTitle,
    int pointsCost,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF2DD4BF).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.verified,
                  color: Color(0xFF2DD4BF),
                  size: 48,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Redemption Successful! 🎉',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                rewardTitle,
                style: const TextStyle(fontSize: 16, color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF2DD4BF), width: 2),
                ),
                child: Column(
                  children: [
                    const Text(
                      'YOUR VOUCHER CODE',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      voucherCode,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2DD4BF),
                        letterSpacing: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: voucherCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Voucher code copied to clipboard!'),
                            backgroundColor: Color(0xFF2DD4BF),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: const Text('Copy Code'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF2DD4BF),
                        side: const BorderSide(color: Color(0xFF2DD4BF)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.amber.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Show this code to staff to claim your reward',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                      },
                      child: const Text('Close'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        // Navigate to transaction history to see redemption
                        _tabController.animateTo(0);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2DD4BF),
                      ),
                      child: const Text('View History'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _redeemReward(
    Map<String, dynamic> reward,
    int currentPoints,
  ) async {
    final cost = reward['cost'] as int;
    if (currentPoints < cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not enough points!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Redeem ${reward['title']}?'),
        content: Text(
          'This will cost $cost points.\n\n${reward['description']}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2DD4BF),
            ),
            child: const Text('Redeem'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // Show processing popup while we handle redemption
      _showProcessingDialog();

      try {
        // Double-check points before deduction to prevent race conditions
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(_uid)
            .get();
        final data = userDoc.data() ?? {};
        // Check both pointsMonthly and points fields (same logic as _computeStats)
        final actualPoints =
            data['pointsMonthly'] as int? ?? data['points'] as int? ?? 0;

        // Points validation

        if (actualPoints < cost) {
          Navigator.of(context, rootNavigator: true).pop(); // close processing
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Insufficient points! You have $actualPoints but need $cost points.',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }

        // Generate unique voucher code
        final voucherCode = _generateVoucherCode();

        // Deduct points from user account (update both fields to stay in sync)
        await FirebaseFirestore.instance.collection('users').doc(_uid).update({
          'points': FieldValue.increment(-cost),
          'pointsMonthly': FieldValue.increment(-cost),
        });

        // Record redemption in pointHistory subcollection
        try {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(_uid)
              .collection('pointHistory')
              .add({
                'points': -cost,
                'reason': 'Redeemed: ${reward['title']}',
                'type': 'redeemed',
                'timestamp': FieldValue.serverTimestamp(),
                'voucherCode': voucherCode,
              });
        } catch (e) {
          print('Warning: Could not save to pointHistory: $e');
          // Continue anyway, the redemption record below is more important
        }

        // Save redemption to Firestore with voucher code (this is the critical record)
        await FirebaseFirestore.instance.collection('redemptions').add({
          'userId': _uid,
          'rewardTitle': reward['title'],
          'pointsCost': cost,
          'voucherCode': voucherCode,
          'timestamp': FieldValue.serverTimestamp(),
          'status': 'pending',
          'claimed': false,
        });

        if (mounted) {
          Navigator.of(context, rootNavigator: true).pop(); // close processing
          setState(() {}); // Refresh to update points
          _showVoucherDialog(voucherCode, reward['title'], cost);
        }
      } catch (e) {
        Navigator.of(context, rootNavigator: true).pop(); // close processing
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Redemption failed: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _showProcessingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: const [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Processing redemption...'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2DD4BF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2DD4BF),
        foregroundColor: Colors.white,
        title: const Text('Rewards & Points'),
        centerTitle: true,
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: 'History', icon: Icon(Icons.history, size: 20)),
            Tab(text: 'Rewards', icon: Icon(Icons.card_giftcard, size: 20)),
            Tab(text: 'Leaderboard', icon: Icon(Icons.leaderboard, size: 20)),
          ],
        ),
      ),
      body: StreamBuilder<Map<String, dynamic>>(
        stream: _statsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final stats = snapshot.data ?? {};
          final pointsMonthly = stats['pointsMonthly'] ?? 0;
          final pointsTotal = stats['pointsTotal'] ?? pointsMonthly;

          return Column(
            children: [
              const SizedBox(height: 12),
              // Total points card
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2DD4BF).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.stars,
                          color: Color(0xFF2DD4BF),
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'This Month',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$pointsMonthly',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${stats['totalDisposals'] ?? 0} disposals',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          Text(
                            'All-time: $pointsTotal pts',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF2DD4BF),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildHistoryTab(),
                    _buildRewardsTab(stats),
                    _buildLeaderboardTab(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
