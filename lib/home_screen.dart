import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_service.dart';
import 'main.dart';
import 'rewards_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();
  final _db = FirebaseFirestore.instance;

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<int> _getUserRank() async {
    try {
      final usersSnap = await _db.collection('users').get();
      List<Map<String, dynamic>> leaderboard = [];

      for (var userDoc in usersSnap.docs) {
        final userData = userDoc.data();
        final userRole = userData['role'] ?? 'user';
        if (userRole == 'admin' || userData['name'] == null) continue;

        final points =
            userData['pointsMonthly'] as int? ??
            userData['points'] as int? ??
            0;
        leaderboard.add({'userId': userDoc.id, 'points': points});
      }

      leaderboard.sort(
        (a, b) => (b['points'] as int).compareTo(a['points'] as int),
      );

      final rank = leaderboard.indexWhere(
        (entry) => entry['userId'] == _currentUserId,
      );
      return rank == -1 ? leaderboard.length : rank + 1;
    } catch (e) {
      return 0;
    }
  }

  Future<int> _getEligibleUsersCount() async {
    try {
      final usersSnap = await _db.collection('users').get();
      int count = 0;
      for (var userDoc in usersSnap.docs) {
        final userData = userDoc.data();
        final userRole = userData['role'] ?? 'user';
        if (userRole == 'admin' || userData['name'] == null) continue;
        count++;
      }
      return count;
    } catch (e) {
      return 0;
    }
  }

  Future<int> _getStreak() async {
    try {
      final disposalsSnap = await _db
          .collection('disposals')
          .where('userId', isEqualTo: _currentUserId)
          .orderBy('timestamp', descending: true)
          .get();

      if (disposalsSnap.docs.isEmpty) return 0;

      int streak = 0;
      DateTime? lastDate;

      for (var doc in disposalsSnap.docs) {
        final timestamp = doc.data()['timestamp'] as Timestamp?;
        if (timestamp == null) continue;

        final disposalDate = DateTime(
          timestamp.toDate().year,
          timestamp.toDate().month,
          timestamp.toDate().day,
        );

        if (lastDate == null) {
          // First disposal - check if it's today or yesterday
          final today = DateTime.now();
          final todayDate = DateTime(today.year, today.month, today.day);
          final yesterday = todayDate.subtract(const Duration(days: 1));

          if (disposalDate.isAtSameMomentAs(todayDate) ||
              disposalDate.isAtSameMomentAs(yesterday)) {
            streak = 1;
            lastDate = disposalDate;
          } else {
            break; // Streak broken
          }
        } else {
          // Check if this disposal is exactly 1 day before the last one
          final expectedDate = lastDate.subtract(const Duration(days: 1));
          if (disposalDate.isAtSameMomentAs(expectedDate) ||
              disposalDate.isAtSameMomentAs(lastDate)) {
            if (!disposalDate.isAtSameMomentAs(lastDate)) {
              streak++;
            }
            lastDate = disposalDate;
          } else {
            break; // Streak broken
          }
        }
      }

      return streak;
    } catch (e) {
      return 0;
    }
  }

  Future<void> _handleSignOut() async {
    try {
      await _authService.signOut();
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sign out failed: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_currentUserId.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: const Color(0xFF2DD4BF),
      body: SafeArea(
        child: Column(
          children: [
            // Top Header
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  // Status bar and profile
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: _handleSignOut,
                        icon: const Icon(
                          Icons.logout,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      StreamBuilder<DocumentSnapshot>(
                        stream: _db
                            .collection('users')
                            .doc(_currentUserId)
                            .snapshots(),
                        builder: (context, snapshot) {
                          String name = 'User';
                          if (snapshot.hasData && snapshot.data != null) {
                            final data =
                                snapshot.data!.data() as Map<String, dynamic>?;
                            name = data?['name'] as String? ?? 'User';
                          }
                          return Row(
                            children: [
                              Text(
                                name.split(' ').first,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const CircleAvatar(
                                radius: 18,
                                backgroundColor: Colors.white24,
                                child: Icon(
                                  Icons.person,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Point Balance - CONNECTED TO FIREBASE
                  StreamBuilder<DocumentSnapshot>(
                    stream: _db
                        .collection('users')
                        .doc(_currentUserId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) {
                        return const CircularProgressIndicator(
                          color: Colors.white,
                        );
                      }

                      final data =
                          snapshot.data!.data() as Map<String, dynamic>?;
                      final points = data?['pointsMonthly'] ?? 0;

                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Points This Month',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Text(
                                      '$points',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 36,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'pts',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 18,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          // Reward button - NOW FUNCTIONAL
                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const RewardsScreen(),
                                ),
                              );
                            },
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white24,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.card_giftcard,
                                    color: Colors.white,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Rewards',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 32),

                  // Student Stats - PRACTICAL & GAMIFIED
                  StreamBuilder<QuerySnapshot>(
                    stream: _db
                        .collection('disposals')
                        .where('userId', isEqualTo: _currentUserId)
                        .snapshots(),
                    builder: (context, snapshot) {
                      final totalDisposals = snapshot.data?.docs.length ?? 0;

                      return FutureBuilder<Map<String, int>>(
                        future:
                            Future.wait([
                              _getUserRank(),
                              _getStreak(),
                              _getEligibleUsersCount(),
                            ]).then(
                              (results) => {
                                'rank': results[0] as int,
                                'streak': results[1] as int,
                                'total': results[2] as int,
                              },
                            ),
                        builder: (context, futureSnapshot) {
                          final rank = futureSnapshot.data?['rank'] ?? 0;
                          final streak = futureSnapshot.data?['streak'] ?? 0;
                          final totalUsers = futureSnapshot.data?['total'] ?? 0;

                          return Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFF2DD4BF,
                                        ).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Icon(
                                        Icons.eco,
                                        color: Color(0xFF2DD4BF),
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Text(
                                      'Your Impact This Month',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF2DD4BF),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _buildStatCard(
                                      'Items',
                                      '$totalDisposals',
                                      'Recycled',
                                      Icons.recycling,
                                      const Color(0xFF2DD4BF),
                                    ),
                                    _buildStatCard(
                                      'Rank',
                                      rank > 0 ? '#$rank' : '-',
                                      'of $totalUsers',
                                      Icons.emoji_events,
                                      const Color(0xFFFFA726),
                                    ),
                                    _buildStatCard(
                                      'Streak',
                                      '$streak',
                                      'Days',
                                      Icons.local_fire_department,
                                      const Color(0xFFFF5722),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),

            // Main Content
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Available Recycling Bins
                      const Text(
                        'Available Recycling Bins',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF2DD4BF),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 3 Recycling Categories - ONLY THE ONES YOU HAVE
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Expanded(
                            child: _buildRecycleItem(
                              'Plastic',
                              Icons.recycling,
                              const Color(0xFF2196F3),
                              'Bottles, containers, bags',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildRecycleItem(
                              'Paper',
                              Icons.description,
                              const Color(0xFFFFA726),
                              'Cardboard, newspapers, books',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildRecycleItem(
                              'Metal',
                              Icons.build,
                              const Color(0xFF66BB6A),
                              'Cans, aluminum foil',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 32),

                      // Recent Activity Feed - NEW!
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Recent Activity',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2DD4BF),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              // Navigate to full history
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'View full history in Account tab',
                                  ),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                            child: const Text(
                              'View All',
                              style: TextStyle(color: Color(0xFF2DD4BF)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      StreamBuilder<QuerySnapshot>(
                        stream: _db
                            .collection('disposals')
                            .where('userId', isEqualTo: _currentUserId)
                            .orderBy('timestamp', descending: true)
                            .limit(3)
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData ||
                              snapshot.data!.docs.isEmpty) {
                            return Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Center(
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.recycling,
                                      size: 48,
                                      color: Colors.grey,
                                    ),
                                    SizedBox(height: 12),
                                    Text(
                                      'No recycling activity yet',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 16,
                                      ),
                                    ),
                                    SizedBox(height: 4),
                                    Text(
                                      'Scan QR code to start recycling!',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }

                          return Column(
                            children: snapshot.data!.docs.map((doc) {
                              final data = doc.data() as Map<String, dynamic>;
                              return _buildActivityItem(data);
                            }).toList(),
                          );
                        },
                      ),
                      const SizedBox(height: 24),

                      // Quick Tips
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2DD4BF).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(
                              0xFF2DD4BF,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.lightbulb_outline,
                              color: Color(0xFF2DD4BF),
                              size: 32,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '💡 Quick Tip',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF2DD4BF),
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Always rinse containers before recycling to avoid contamination!',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    String unit,
    IconData icon,
    Color iconColor,
  ) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(
              color: iconColor,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.black87,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            unit,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _buildRecycleItem(
    String title,
    IconData icon,
    Color color,
    String description,
  ) {
    return GestureDetector(
      onTap: () => _showBinInfo(title, description, color),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityItem(Map<String, dynamic> data) {
    final timestamp = (data['timestamp'] as Timestamp?)?.toDate();
    final binType =
        (data['binType'] ?? data['type'] ?? data['itemType'] ?? 'General')
            .toString();
    final binLabel = () {
      final t = binType.toLowerCase();
      if (t.contains('plastic')) return 'Plastic waste recycled';
      if (t.contains('paper')) return 'Paper waste recycled';
      if (t.contains('metal')) return 'Metal waste recycled';
      final cleaned = binType.trim();
      final leadingUpper = cleaned.isNotEmpty
          ? '${cleaned[0].toUpperCase()}${cleaned.substring(1)}'
          : 'General';
      return '$leadingUpper waste recycled';
    }();
    final points =
        data['pointsAwarded'] as int? ??
        data['points'] as int? ??
        data['pointsEarned'] as int? ??
        10; // default to base award so UI isn't 0

    String timeAgo = 'Just now';
    if (timestamp != null) {
      final diff = DateTime.now().difference(timestamp);
      if (diff.inDays > 0) {
        timeAgo = '${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
      } else if (diff.inHours > 0) {
        timeAgo = '${diff.inHours} hour${diff.inHours > 1 ? 's' : ''} ago';
      } else if (diff.inMinutes > 0) {
        timeAgo =
            '${diff.inMinutes} minute${diff.inMinutes > 1 ? 's' : ''} ago';
      }
    }

    IconData icon;
    Color color;
    switch (binType.toLowerCase()) {
      case 'plastic':
        icon = Icons.recycling;
        color = const Color(0xFF2196F3);
        break;
      case 'paper':
        icon = Icons.description;
        color = const Color(0xFFFFA726);
        break;
      case 'metal':
        icon = Icons.build;
        color = const Color(0xFF66BB6A);
        break;
      default:
        icon = Icons.recycling;
        color = const Color(0xFF2DD4BF);
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  binLabel,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  timeAgo,
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF2DD4BF).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '+$points pts',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2DD4BF),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showBinInfo(String title, String description, Color color) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(
              title == 'Plastic'
                  ? Icons.recycling
                  : title == 'Paper'
                  ? Icons.description
                  : Icons.build,
              color: color,
              size: 28,
            ),
            const SizedBox(width: 12),
            Text('$title Recycling', style: TextStyle(color: color)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What can be recycled:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text('✓ $description'),
            const SizedBox(height: 16),
            Text(
              'How to recycle:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 8),
            const Text('1. Scan QR code on the bin'),
            const Text('2. Wait for lid to open'),
            const Text('3. Place item inside'),
            const Text('4. Earn 15 points!'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Always rinse and dry items before recycling!',
                      style: TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it!'),
          ),
        ],
      ),
    );
  }
}
