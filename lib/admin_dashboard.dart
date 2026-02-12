import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'auth_service.dart';
import 'main.dart';
import 'dart:async';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(
    length: 3,
    vsync: this,
  );
  final _authService = AuthService();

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
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2DD4BF),
      appBar: AppBar(
        backgroundColor: const Color(0xFF2DD4BF),
        foregroundColor: Colors.white,
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _handleSignOut,
            tooltip: 'Logout',
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          isScrollable: false,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard), text: 'Overview'),
            Tab(icon: Icon(Icons.delete_outline), text: 'Bins'),
            Tab(icon: Icon(Icons.people_alt_outlined), text: 'Users'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_OverviewTab(), _BinsTab(), _UsersTab()],
      ),
    );
  }
}

// ============================================
// OVERVIEW TAB - Real-time Bin Monitoring
// ============================================
class _OverviewTab extends StatefulWidget {
  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  static const String _firebaseBaseUrl =
      'https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app';

  // Known bin IDs to monitor
  final List<String> _knownBinIds = ['bin_001', 'bin_002', 'bin_003'];
  static const Duration _heartbeatTimeout = Duration(seconds: 30);

  Map<String, Map<String, dynamic>> _binStatuses = {};
  final Map<String, int> _lastHeartbeatCounter = {};
  final Map<String, DateTime> _lastSeen = {};
  List<String> _alerts = [];
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    // Initial fetch
    _fetchAllBinStatuses();

    // Poll every 5 seconds for real-time updates
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (mounted) {
        _fetchAllBinStatuses();
      } else {
        timer.cancel();
      }
    });
  }

  Future<void> _fetchAllBinStatuses() async {
    for (final binId in _knownBinIds) {
      await _fetchBinStatus(binId);
    }
    _analyzeAlerts();
  }

  Future<void> _fetchBinStatus(String binId) async {
    try {
      // Fetch status
      final statusUrl = Uri.parse('$_firebaseBaseUrl/bins/$binId/status.json');
      final statusResponse = await http
          .get(statusUrl)
          .timeout(const Duration(seconds: 5));

      // Fetch heartbeat counter
      final heartbeatUrl = Uri.parse(
        '$_firebaseBaseUrl/bins/$binId/heartbeat.json',
      );
      final heartbeatResponse = await http
          .get(heartbeatUrl)
          .timeout(const Duration(seconds: 5));

      if (statusResponse.statusCode == 200) {
        final status = json.decode(statusResponse.body);
        final heartbeat = json.decode(heartbeatResponse.body);

        final now = DateTime.now();
        final currentCounter = (heartbeat is int) ? heartbeat : 0;
        final hasPrevious = _lastHeartbeatCounter.containsKey(binId);
        final previousCounter = _lastHeartbeatCounter[binId] ?? 0;

        bool heartbeatChanged = false;
        if (hasPrevious &&
            currentCounter != previousCounter &&
            currentCounter > 0) {
          heartbeatChanged = true;
          _lastSeen[binId] = now;
        }

        // Store current counter for next comparison
        _lastHeartbeatCounter[binId] = currentCounter;

        final lastSeenTime = _lastSeen[binId];
        final bool isOnline =
            heartbeatChanged ||
            (lastSeenTime != null &&
                now.difference(lastSeenTime) <= _heartbeatTimeout);

        if (mounted) {
          setState(() {
            _binStatuses[binId] = {
              'status': status?.toString() ?? 'unknown',
              'heartbeat': currentCounter,
              'isOnline': isOnline,
              'lastSeen': lastSeenTime,
            };
          });
        }
      }
    } catch (e) {
      print('Error fetching bin $binId status: $e');
      // Mark as offline on error
      if (mounted) {
        setState(() {
          _binStatuses[binId] = {
            'status': 'error',
            'heartbeat': 0,
            'isOnline': false,
            'lastSeen': _lastSeen[binId],
          };
        });
      }
    }
  }

  void _analyzeAlerts() {
    final alerts = <String>[];
    final now = DateTime.now();

    _binStatuses.forEach((binId, binData) {
      final status = binData['status']?.toString() ?? 'unknown';
      final isOnline = binData['isOnline'] ?? false;
      final lastSeenTime = binData['lastSeen'] as DateTime?;

      // Check if bin is offline
      if (!isOnline && lastSeenTime != null) {
        final minutesAgo = now.difference(lastSeenTime).inMinutes;
        if (minutesAgo > 1) {
          alerts.add('🔴 $binId: OFFLINE (${minutesAgo}min ago)');
        }
      }

      // Check for error status
      if (status.toLowerCase().contains('error')) {
        alerts.add('⚠️ $binId: ERROR STATUS');
      }

      // Check if lid stuck open
      if (status == 'open' && lastSeenTime != null) {
        final minutesOpen = now.difference(lastSeenTime).inMinutes;
        if (minutesOpen > 5) {
          alerts.add('⚠️ $binId: LID STUCK OPEN? (${minutesOpen}min)');
        }
      }
    });

    if (mounted) {
      setState(() {
        _alerts = alerts;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
          // System Status Header
          _buildSystemStatusCard(),
          const SizedBox(height: 16),

          // Maintenance Alerts
          if (_alerts.isNotEmpty) ...[
            _buildAlertsCard(),
            const SizedBox(height: 16),
          ],

          // Real-time Bin Status Cards
          Text(
            'Bin Status Monitor',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          if (_binStatuses.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('No bins connected')),
              ),
            )
          else
            ..._binStatuses.entries.map(
              (entry) => _buildBinStatusCard(entry.key, entry.value),
            ),

          const SizedBox(height: 16),

          // Usage Statistics
          _buildUsageStatistics(),
        ],
      ),
    );
  }

  Widget _buildSystemStatusCard() {
    final totalBins = _knownBinIds.length;
    final activeBins = _binStatuses.values.where((data) {
      return data['isOnline'] == true;
    }).length;
    final alertCount = _alerts.length;

    // Determine overall status
    final bool allGood = activeBins == totalBins && alertCount == 0;
    final bool hasIssues = alertCount > 0 || activeBins < totalBins;

    return Card(
      color: alertCount > 0 ? Colors.orange.shade50 : Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  alertCount > 0 ? Icons.warning_amber : Icons.check_circle,
                  color: alertCount > 0 ? Colors.orange : Colors.green,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Text(
                  'System Status',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildStatusMetric('Total Bins', '$totalBins', Icons.delete),
                _buildStatusMetric(
                  'Active',
                  '$activeBins',
                  Icons.check_circle_outline,
                ),
                _buildStatusMetric(
                  'Alerts',
                  '$alertCount',
                  Icons.notification_important,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusMetric(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF2DD4BF)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Widget _buildAlertsCard() {
    return Card(
      color: Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.warning, color: Colors.red),
                const SizedBox(width: 8),
                Text(
                  'Maintenance Alerts',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._alerts.map(
              (alert) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(alert, style: const TextStyle(fontSize: 14)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBinStatusCard(String binId, dynamic data) {
    final binData = Map<String, dynamic>.from(data as Map);
    final status = binData['status']?.toString() ?? 'unknown';
    final isOnline = binData['isOnline'] ?? false;
    final lastSeenTime = binData['lastSeen'] as DateTime?;
    final heartbeat = binData['heartbeat'] ?? 0;
    final lastSeenLabel = lastSeenTime != null
        ? 'Last seen: ${_formatTimestamp(lastSeenTime)}'
        : 'No activity yet';
    final connectionLabel = isOnline ? 'Online' : 'Offline';

    // Determine status color and icon
    Color statusColor;
    IconData statusIcon;
    String statusText;

    if (!isOnline) {
      statusColor = Colors.grey;
      statusIcon = Icons.cloud_off;
      statusText = 'OFFLINE';
    } else if (status == 'open') {
      statusColor = Colors.orange;
      statusIcon = Icons.lock_open;
      statusText = 'OPEN';
    } else if (status == 'closed' || status == 'ready') {
      statusColor = Colors.green;
      statusIcon = Icons.lock;
      statusText = 'READY';
    } else if (status == 'disposal_confirmed') {
      statusColor = Colors.blue;
      statusIcon = Icons.check_circle;
      statusText = 'DISPOSAL CONFIRMED';
    } else if (status.contains('error')) {
      statusColor = Colors.red;
      statusIcon = Icons.error;
      statusText = 'ERROR';
    } else {
      statusColor = Colors.amber;
      statusIcon = Icons.help;
      statusText = status.toUpperCase();
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(statusIcon, color: statusColor),
        ),
        title: Text(
          binId.toUpperCase(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                statusText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$connectionLabel • $lastSeenLabel',
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBinDetailRow('Status', statusText, statusIcon),
                _buildBinDetailRow(
                  'Connection',
                  connectionLabel,
                  isOnline ? Icons.wifi : Icons.wifi_off,
                ),
                _buildBinDetailRow('Heartbeat', '#$heartbeat', Icons.favorite),
                if (lastSeenTime != null)
                  _buildBinDetailRow(
                    'Last Activity',
                    _formatTimestamp(lastSeenTime),
                    Icons.access_time,
                  ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton.icon(
                      onPressed: isOnline
                          ? () => _sendCommand(binId, 'OPEN')
                          : null,
                      icon: const Icon(Icons.lock_open, size: 16),
                      label: const Text('Open Lid'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2DD4BF),
                        foregroundColor: Colors.white,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _viewBinDetails(binId),
                      icon: const Icon(Icons.analytics, size: 16),
                      label: const Text('View Stats'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBinDetailRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey[600]),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildUsageStatistics() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _computeUsageStats(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final stats = snapshot.data!;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Usage Statistics (24h)',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatColumn(
                      'Total Uses',
                      '${stats['totalUses']}',
                      Icons.recycling,
                    ),
                    _buildStatColumn(
                      'Avg Time',
                      '${stats['avgTime']}s',
                      Icons.timer,
                    ),
                    _buildStatColumn(
                      'Active Users',
                      '${stats['activeUsers']}',
                      Icons.people,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStatColumn(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF2DD4BF), size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Future<Map<String, dynamic>> _computeUsageStats() async {
    final oneDayAgo = DateTime.now().subtract(const Duration(days: 1));

    final disposalsSnapshot = await FirebaseFirestore.instance
        .collection('disposals')
        .where('timestamp', isGreaterThan: Timestamp.fromDate(oneDayAgo))
        .get();

    final totalUses = disposalsSnapshot.docs.length;
    final activeUsers = disposalsSnapshot.docs
        .map((doc) => doc.data()['userId'])
        .toSet()
        .length;

    // Calculate average disposal time (placeholder - would need timestamps)
    const avgTime = 15; // Placeholder: 15 seconds average

    return {
      'totalUses': totalUses,
      'avgTime': avgTime,
      'activeUsers': activeUsers,
    };
  }

  String _formatTimestamp(DateTime? dt) {
    if (dt == null) return 'Unknown';
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Future<void> _sendCommand(String binId, String command) async {
    try {
      final url = Uri.parse('$_firebaseBaseUrl/bins/$binId/lidCommand.json');
      final response = await http
          .put(
            url,
            body: json.encode(command),
            headers: {'Content-Type': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✓ Command "$command" sent to $binId'),
            backgroundColor: Colors.green,
          ),
        );
        // Refresh status immediately
        await _fetchBinStatus(binId);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send command: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _viewBinDetails(String binId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$binId Statistics'),
        content: const Text('Detailed bin analytics coming soon...'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _BinsTab extends StatefulWidget {
  const _BinsTab();

  @override
  State<_BinsTab> createState() => _BinsTabState();
}

class _BinsTabState extends State<_BinsTab> {
  Stream<QuerySnapshot<Map<String, dynamic>>> _bins() =>
      FirebaseFirestore.instance.collection('bins').snapshots();

  Future<void> _resetBin(String id) async {
    await FirebaseFirestore.instance.collection('bins').doc(id).update({
      'status': 'empty',
      'lastReset': FieldValue.serverTimestamp(),
    });
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Bin $id reset successfully')));
    }
  }

  Future<void> _showAddBinDialog() async {
    final binIdController = TextEditingController();
    final typeController = TextEditingController(text: 'General Waste');
    final locationController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add New Bin'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: binIdController,
                decoration: const InputDecoration(
                  labelText: 'Bin ID',
                  hintText: 'bin_001',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: typeController,
                decoration: const InputDecoration(
                  labelText: 'Bin Type',
                  hintText: 'General Waste, Recycling, etc.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'Building A, Floor 1',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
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
              foregroundColor: Colors.white,
            ),
            child: const Text('Add Bin'),
          ),
        ],
      ),
    );

    if (result == true && binIdController.text.isNotEmpty) {
      await _addBin(
        binIdController.text,
        typeController.text,
        locationController.text,
      );
    }
  }

  Future<void> _showEditBinDialog(
    String binId,
    Map<String, dynamic> data,
  ) async {
    final typeController = TextEditingController(text: data['type'] ?? '');
    final locationController = TextEditingController(
      text: data['location'] ?? '',
    );

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Edit $binId'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: typeController,
                decoration: const InputDecoration(
                  labelText: 'Bin Type',
                  hintText: 'Plastic, Paper, Metal, etc.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: locationController,
                decoration: const InputDecoration(
                  labelText: 'Location',
                  hintText: 'Building / Area',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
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
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );

    if (result == true) {
      await FirebaseFirestore.instance.collection('bins').doc(binId).set({
        'type': typeController.text.trim(),
        'location': locationController.text.trim(),
      }, SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Bin $binId updated')));
      }
    }
  }

  Future<void> _addBin(String binId, String type, String location) async {
    try {
      await FirebaseFirestore.instance.collection('bins').doc(binId).set({
        'type': type,
        'location': location,
        'status': 'empty',
        'createdAt': FieldValue.serverTimestamp(),
        'lastReset': FieldValue.serverTimestamp(),
      });

      // Also create in Realtime Database
      await FirebaseDatabase.instance.ref('bins/$binId').set({
        'status': 'ready',
        'lidCommand': '',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bin $binId added successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding bin: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteBin(String binId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Bin'),
        content: Text(
          'Are you sure you want to delete $binId? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        // Delete from Firestore
        await FirebaseFirestore.instance.collection('bins').doc(binId).delete();

        // Delete from Realtime Database
        await FirebaseDatabase.instance.ref('bins/$binId').remove();

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Bin $binId deleted')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error deleting bin: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<Map<String, dynamic>> _getBinStats(String binId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final disposals = await FirebaseFirestore.instance
        .collection('disposals')
        .where('binId', isEqualTo: binId)
        .where('timestamp', isGreaterThan: Timestamp.fromDate(today))
        .get();

    final totalDisposals = await FirebaseFirestore.instance
        .collection('disposals')
        .where('binId', isEqualTo: binId)
        .get();

    return {
      'today': disposals.docs.length,
      'total': totalDisposals.docs.length,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Bin Management',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                ElevatedButton.icon(
                  onPressed: _showAddBinDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Add Bin'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2DD4BF),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _bins(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Error loading bins: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 64,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        const Text('No bins registered'),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: _showAddBinDialog,
                          child: const Text('Add Your First Bin'),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final data = d.data();
                    return _buildBinCard(d.id, data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBinCard(String binId, Map<String, dynamic> data) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2DD4BF).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.delete_outline,
                    color: Color(0xFF2DD4BF),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        binId.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Type: ${data['type'] ?? 'Unknown'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      Text(
                        'Location: ${data['location'] ?? 'Not set'}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit, color: Color(0xFF2DD4BF)),
                  onPressed: () => _showEditBinDialog(binId, data),
                  tooltip: 'Edit bin',
                ),
              ],
            ),
            const SizedBox(height: 16),
            FutureBuilder<Map<String, dynamic>>(
              future: _getBinStats(binId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('Today', '—', Icons.today),
                      _buildStatItem('Total', '—', Icons.analytics),
                    ],
                  );
                }

                if (snapshot.hasError) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('Today', '—', Icons.today),
                      _buildStatItem('Total', '—', Icons.analytics),
                    ],
                  );
                }

                final stats = snapshot.data ?? {'today': 0, 'total': 0};
                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatItem('Today', '${stats['today']}', Icons.today),
                    _buildStatItem(
                      'Total',
                      '${stats['total']}',
                      Icons.analytics,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: const Color(0xFF2DD4BF)),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }
}

// ============================================
// USERS TAB - Anti-Cheating & User Management
// ============================================
class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  Stream<QuerySnapshot<Map<String, dynamic>>> _users() => FirebaseFirestore
      .instance
      .collection('users')
      .orderBy('createdAt', descending: true)
      .snapshots();

  Widget _buildStatusBadge(String status) {
    Color color;
    IconData icon;

    switch (status) {
      case 'suspended':
        color = Colors.red;
        icon = Icons.block;
        break;
      case 'flagged':
        color = Colors.orange;
        icon = Icons.flag;
        break;
      default:
        color = Colors.green;
        icon = Icons.check_circle;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            status.toUpperCase(),
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Text(
                  'User Management',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          // Users list
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _users(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'Error loading users: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                var docs = snapshot.data!.docs;

                if (docs.isEmpty) {
                  return const Center(child: Text('No users'));
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final d = docs[i];
                    final u = d.data();
                    final status = u['status'] ?? 'active';

                    return Card(
                      elevation: 1,
                      child: ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: status == 'suspended'
                                ? Colors.red.withOpacity(0.1)
                                : const Color(0xFF2DD4BF).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            status == 'suspended'
                                ? Icons.person_off
                                : Icons.person_outline,
                            color: status == 'suspended'
                                ? Colors.red
                                : const Color(0xFF2DD4BF),
                          ),
                        ),
                        title: Text(
                          u['name'] ?? d.id,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u['email'] ?? '',
                              style: const TextStyle(fontSize: 12),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Text(
                                  'Points: ${u['pointsMonthly'] ?? 0}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                const SizedBox(width: 12),
                                _buildStatusBadge(status),
                              ],
                            ),
                          ],
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (value) {
                            switch (value) {
                              case 'toggle_suspend':
                                _toggleSuspend(d.id, status);
                                break;
                              case 'reset_points':
                                _resetPoints(d.id);
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'toggle_suspend',
                              child: Text(
                                status == 'suspended'
                                    ? 'Unsuspend user'
                                    : 'Suspend user',
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'reset_points',
                              child: Text('Reset points to 0'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleSuspend(String userId, String currentStatus) async {
    final makeSuspended = currentStatus != 'suspended';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(makeSuspended ? 'Suspend user?' : 'Unsuspend user?'),
        content: Text(
          makeSuspended
              ? 'This will block the user from accessing the app.'
              : 'Allow this user to access the app again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(makeSuspended ? 'Suspend' : 'Unsuspend'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'status': makeSuspended ? 'suspended' : 'active',
      }, SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              makeSuspended ? 'User suspended' : 'User unsuspended',
            ),
          ),
        );
      }
    }
  }

  Future<void> _resetPoints(String userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset points to 0?'),
        content: const Text(
          'This will set pointsMonthly, pointsTotal, and legacy points to 0.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Reset'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'pointsMonthly': 0,
        'pointsTotal': 0,
        'points': 0,
        'pointsLocked': true, // Prevent auto-recalc from restoring old totals
      }, SetOptions(merge: true));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Points reset to 0')));
      }
    }
  }
}
