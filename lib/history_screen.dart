import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class HistoryScreen extends StatefulWidget {
  final String title;
  final bool isRecycleHistory;

  const HistoryScreen({
    super.key,
    required this.title,
    this.isRecycleHistory = false,
  });

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with SingleTickerProviderStateMixin {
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

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Transaction History',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF2DD4BF),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: const Color(0xFF2DD4BF),
            child: TabBar(
              controller: _tabController,
              indicatorColor: Colors.white,
              indicatorWeight: 3,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
              tabs: const [
                Tab(text: 'All'),
                Tab(text: 'Earned'),
                Tab(text: 'Redeemed'),
              ],
            ),
          ),
        ),
      ),
      body: user == null
          ? const Center(child: Text('Please login to view history'))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildAllTransactions(user.uid),
                _buildEarnedTransactions(user.uid),
                _buildRedeemedTransactions(user.uid),
              ],
            ),
    );
  }

  Widget _buildAllTransactions(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('pointHistory')
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return _buildEmptyState(
            icon: Icons.receipt_long,
            message: 'No transactions yet',
            subtitle: 'Start recycling to earn points!',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final points = data['points'] as int? ?? 0;
            final reason = data['reason'] as String? ?? 'Unknown';
            final type = data['type'] as String? ?? 'earned';
            final timestamp = data['timestamp'] as Timestamp?;
            final date = timestamp?.toDate() ?? DateTime.now();

            return _buildTransactionCard(
              points: points,
              reason: reason,
              type: type,
              date: date,
            );
          },
        );
      },
    );
  }

  Widget _buildEarnedTransactions(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('pointHistory')
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final allDocs = snapshot.data?.docs ?? [];
        final docs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final type = data['type'] as String?;
          return type == null || type == 'earned';
        }).toList();

        if (docs.isEmpty) {
          return _buildEmptyState(
            icon: Icons.add_circle_outline,
            message: 'No points earned yet',
            subtitle: 'Recycle items to earn points!',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final points = data['points'] as int? ?? 0;
            final reason = data['reason'] as String? ?? 'Unknown';
            final type = data['type'] as String? ?? 'earned';
            final timestamp = data['timestamp'] as Timestamp?;
            final date = timestamp?.toDate() ?? DateTime.now();

            return _buildTransactionCard(
              points: points,
              reason: reason,
              type: type,
              date: date,
            );
          },
        );
      },
    );
  }

  Widget _buildRedeemedTransactions(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('pointHistory')
          .orderBy('timestamp', descending: true)
          .limit(50)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final allDocs = snapshot.data?.docs ?? [];
        final docs = allDocs.where((doc) {
          final data = doc.data() as Map<String, dynamic>;
          final type = data['type'] as String?;
          return type == 'redeemed';
        }).toList();

        if (docs.isEmpty) {
          return _buildEmptyState(
            icon: Icons.redeem,
            message: 'No rewards redeemed',
            subtitle: 'Use your points to get rewards!',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final points = data['points'] as int? ?? 0;
            final reason = data['reason'] as String? ?? 'Unknown';
            final type = data['type'] as String? ?? 'redeemed';
            final timestamp = data['timestamp'] as Timestamp?;
            final date = timestamp?.toDate() ?? DateTime.now();

            return _buildTransactionCard(
              points: points,
              reason: reason,
              type: type,
              date: date,
            );
          },
        );
      },
    );
  }

  Widget _buildTransactionCard({
    required int points,
    required String reason,
    required String type,
    required DateTime date,
  }) {
    final isEarned = type == 'earned';
    final iconData = isEarned ? Icons.add_circle : Icons.remove_circle;
    final iconColor = isEarned
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);
    final pointsText = isEarned ? '+$points pts' : '-$points pts';
    final pointsColor = isEarned
        ? const Color(0xFF10B981)
        : const Color(0xFFEF4444);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: iconColor.withOpacity(0.1),
          child: Icon(iconData, color: iconColor, size: 24),
        ),
        title: Text(
          reason,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
        subtitle: Text(
          DateFormat('MMM dd, yyyy • hh:mm a').format(date),
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            pointsText,
            style: TextStyle(
              color: pointsColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String message,
    required String subtitle,
  }) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}
