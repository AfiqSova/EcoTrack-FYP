import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'user_service.dart';
import 'disposal_service.dart';

class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  String? _lastBinId;
  Map<String, dynamic>? _lastBin;
  final MobileScannerController _scannerController = MobileScannerController(
    formats: [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
  );
  bool _handling = false;
  String? _error;
  String? _selectedBinType; // Selected bin type
  bool _showScanner = false; // Control scanner visibility

  @override
  void initState() {
    super.initState();
  }

  // Calculate user's current streak
  Future<int> _getCurrentStreak(String userId) async {
    try {
      final disposalsSnap = await FirebaseFirestore.instance
          .collection('disposals')
          .where('userId', isEqualTo: userId)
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
          final today = DateTime.now();
          final todayDate = DateTime(today.year, today.month, today.day);
          final yesterday = todayDate.subtract(const Duration(days: 1));

          if (disposalDate.isAtSameMomentAs(todayDate) ||
              disposalDate.isAtSameMomentAs(yesterday)) {
            streak = 1;
            lastDate = disposalDate;
          } else {
            break;
          }
        } else {
          final expectedDate = lastDate.subtract(const Duration(days: 1));
          if (disposalDate.isAtSameMomentAs(expectedDate) ||
              disposalDate.isAtSameMomentAs(lastDate)) {
            if (!disposalDate.isAtSameMomentAs(lastDate)) {
              streak++;
            }
            lastDate = disposalDate;
          } else {
            break;
          }
        }
      }

      return streak;
    } catch (e) {
      return 0;
    }
  }

  // Check for streak milestones and award bonus points
  Future<Map<String, dynamic>?> _checkStreakBonus(String userId) async {
    try {
      final currentStreak = await _getCurrentStreak(userId);

      // Milestone definitions: days -> bonus points
      final milestones = {7: 50, 14: 100, 30: 300};

      // Check if user hit any milestone
      if (!milestones.containsKey(currentStreak)) {
        return null; // Not a milestone
      }

      final bonusPoints = milestones[currentStreak]!;

      // Get user document
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();

      final userData = userDoc.data();
      final awardedBonuses = List<int>.from(
        userData?['streakBonusesAwarded'] ?? [],
      );

      // Check if this milestone was already awarded
      if (awardedBonuses.contains(currentStreak)) {
        return null; // Already awarded
      }

      // Award bonus points
      await UserService().addPoints(
        userId,
        bonusPoints,
        reason: '$currentStreak-day streak bonus',
      );

      // Mark this milestone as awarded
      awardedBonuses.add(currentStreak);
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'streakBonusesAwarded': awardedBonuses,
      });

      return {'streak': currentStreak, 'bonus': bonusPoints};
    } catch (e) {
      print('Error checking streak bonus: $e');
      return null;
    }
  }

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handling) return;
    final barcode = capture.barcodes.firstOrNull;
    final raw = barcode?.rawValue;
    if (raw == null) return;

    // Allow rescanning even if it's the same bin
    final binId = raw.trim();
    setState(() {
      _handling = true;
      _error = null;
    });

    try {
      // Validate bin in Firestore
      final binDoc = await FirebaseFirestore.instance
          .collection('bins')
          .doc(binId)
          .get();
      if (!binDoc.exists) {
        throw Exception('Bin not found.');
      }
      final bin = binDoc.data()!;
      // remember last validated bin
      _lastBinId = binId;
      _lastBin = bin;

      // Validate bin type matches selection
      if (_selectedBinType != null) {
        final binType = (bin['binType'] ?? bin['type'] ?? '')
            .toString()
            .toLowerCase();
        if (!binType.contains(_selectedBinType!.toLowerCase())) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '❌ Wrong bin! You selected $_selectedBinType bin, but scanned a $binType bin.',
                ),
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 3),
              ),
            );
          }
          setState(() => _handling = false);
          return;
        }
      }

      // Ask user to confirm type
      if (!mounted) return;
      print('🎯 Showing bottom sheet'); // DEBUG
      final type = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: false,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (context) => _ConfirmTypeSheet(binId: binId, bin: bin),
      );
      print('🎯 Bottom sheet returned: $type'); // DEBUG
      if (type == null) {
        print('🎯 Type is null, canceling'); // DEBUG
        setState(() => _handling = false);
        return;
      }

      // Small delay to ensure bottom sheet closes completely
      print('🎯 Waiting 300ms for bottom sheet to close'); // DEBUG
      await Future.delayed(const Duration(milliseconds: 300));
      if (!mounted) {
        print('🎯 Widget not mounted after delay'); // DEBUG
        return;
      }
      print('🎯 Widget still mounted'); // DEBUG

      // Start disposal monitoring session
      final user = FirebaseAuth.instance.currentUser;
      print('🎯 User: ${user?.uid}'); // DEBUG
      if (user != null) {
        DisposalService().startScanSession(binId, user.uid);
      }

      // Write OPEN command to Firebase using HTTP (same as ESP32)
      print('🎯 Sending OPEN command via HTTP PUT'); // DEBUG
      final firebaseUrl =
          'https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/bins/$binId/lidCommand.json';
      print('🎯 URL: $firebaseUrl'); // DEBUG

      try {
        final response = await http
            .put(
              Uri.parse(firebaseUrl),
              body: json.encode('OPEN'),
              headers: {'Content-Type': 'application/json'},
            )
            .timeout(const Duration(seconds: 10));

        print(
          '🎯 HTTP Response: ${response.statusCode} - ${response.body}',
        ); // DEBUG

        if (response.statusCode == 200) {
          print('🎯 ✅ OPEN command sent successfully!'); // DEBUG
        } else {
          print('🎯 ❌ HTTP error: ${response.statusCode}'); // DEBUG
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('⚠️ Server error: ${response.statusCode}'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      } catch (e) {
        print('🎯 ❌ HTTP Error: $e'); // DEBUG
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('⚠️ Network error: $e'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }

      if (!mounted) {
        print('🎯 Widget not mounted before dialog'); // DEBUG
        return;
      }
      // Show instruction dialog with manual completion button
      print('🎯 About to show disposal dialog'); // DEBUG
      await _showDisposalInstructionsDialog(binId, type, bin, user);
      print('🎯 Dialog closed'); // DEBUG

      // Reset to bin type selection after completion
      if (mounted) {
        setState(() {
          _showScanner = false;
          _selectedBinType = null;
        });
      }
    } catch (e) {
      setState(() => _error = e.toString());
      await Future.delayed(const Duration(seconds: 2));
    } finally {
      if (mounted) setState(() => _handling = false);
    }
  }

  Future<void> _showDisposalInstructionsDialog(
    String binId,
    String type,
    Map<String, dynamic> bin,
    User? user,
  ) async {
    print('🎯 Showing disposal instructions dialog'); // DEBUG
    int currentStep = 0;
    bool disposalComplete = false;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        print('🎯 Building dialog'); // DEBUG
        return StatefulBuilder(
          builder: (builderContext, setDialogState) {
            return WillPopScope(
              onWillPop: () async => false,
              child: AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                contentPadding: const EdgeInsets.all(24),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Progress indicator (3 steps: Lid Open, Dispose, Complete)
                    Row(
                      children: [
                        _buildStepIndicator(0, currentStep, Icons.lock_open),
                        Expanded(child: _buildStepLine(currentStep >= 1)),
                        _buildStepIndicator(1, currentStep, Icons.delete),
                        Expanded(child: _buildStepLine(currentStep >= 2)),
                        _buildStepIndicator(2, currentStep, Icons.check_circle),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Step content
                    _buildStepContent(currentStep, disposalComplete),

                    const SizedBox(height: 32),

                    // Action button
                    if (currentStep < 2)
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            print(
                              '🎯 Button pressed, current step: $currentStep',
                            ); // DEBUG
                            setDialogState(() {
                              currentStep++;
                              if (currentStep == 2) {
                                disposalComplete = true;
                              }
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2DD4BF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            currentStep == 0
                                ? 'Dispose Your Waste Now'
                                : 'I Completed Disposal',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                    // Completion button
                    if (currentStep == 2) ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            // Show success dialog first, then close instruction dialog
                            await _showSuccessDialog(binId, type, user);
                            if (Navigator.of(dialogContext).canPop()) {
                              Navigator.of(
                                dialogContext,
                              ).pop(); // Close instruction dialog
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2DD4BF),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Awesome! Claim Rewards',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Cancel button
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Cancel'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStepIndicator(int stepIndex, int currentStep, IconData icon) {
    final isActive = currentStep >= stepIndex;
    final isCompleted = currentStep > stepIndex;

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: isActive
            ? const Color(0xFF2DD4BF)
            : Colors.grey.withOpacity(0.2),
        shape: BoxShape.circle,
      ),
      child: Icon(
        isCompleted ? Icons.check : icon,
        color: isActive ? Colors.white : Colors.grey,
        size: 20,
      ),
    );
  }

  Widget _buildStepLine(bool isActive) {
    return Container(
      height: 2,
      color: isActive ? const Color(0xFF2DD4BF) : Colors.grey.withOpacity(0.3),
    );
  }

  Widget _buildStepContent(int step, bool disposalComplete) {
    switch (step) {
      case 0:
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2DD4BF).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.lock_open,
                color: Color(0xFF2DD4BF),
                size: 64,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Step 1: Lid Opening ✓',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'The bin lid is opening automatically! Get ready to dispose your waste.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[700],
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        );
      case 1:
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.delete,
                color: Color(0xFF4CAF50),
                size: 64,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Step 2: Dispose Your Waste',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Put your waste into the bin now. The lid will close automatically after 8 seconds.',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[700],
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        );
      case 2:
        return Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF2DD4BF).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                color: Color(0xFF2DD4BF),
                size: 64,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '🎉 Disposal Complete!',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Great job! You\'ve successfully disposed your waste. Claim your rewards below!',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[700],
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Future<void> _showStreakBonusDialog(int streakDays, int bonusPoints) async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: EdgeInsets.zero,
        content: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFFF5722), Color(0xFFFF7043)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Fire icon for streak
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.local_fire_department,
                  color: Color(0xFFFF5722),
                  size: 64,
                ),
              ),
              const SizedBox(height: 20),

              // Title
              const Text(
                '🔥 STREAK BONUS! 🔥',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Streak days
              Text(
                '$streakDays Days in a Row!',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),

              // Message
              Text(
                'You\'re on fire! Keep up the amazing work!',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white.withOpacity(0.9),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Bonus points card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.stars, color: Color(0xFFFF5722), size: 32),
                    const SizedBox(width: 12),
                    Text(
                      '+$bonusPoints Bonus Points',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFFF5722),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Continue button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFFFF5722),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'Awesome!',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSuccessDialog(String binId, String type, User? user) async {
    // Award points - fixed 15 points per disposal
    if (user != null) {
      const points = 15;
      await UserService().addPoints(
        user.uid,
        points,
        reason: 'Disposal at $binId',
      );

      // Log disposal to Firestore for history tracking
      await FirebaseFirestore.instance.collection('disposals').add({
        'userId': user.uid,
        'binId': binId,
        'itemType': type,
        'type': type,
        'timestamp': FieldValue.serverTimestamp(),
        'source': 'manual_app',
        'points': points,
      });

      // Check for streak bonus
      final streakBonus = await _checkStreakBonus(user.uid);
      if (streakBonus != null && mounted) {
        // Show streak bonus dialog first
        await _showStreakBonusDialog(
          streakBonus['streak'],
          streakBonus['bonus'],
        );
      }
    }

    // Get updated points
    final points = await FirebaseFirestore.instance
        .collection('users')
        .doc(user?.uid)
        .get()
        .then((snap) {
          final data = snap.data();
          return data?['pointsMonthly'] ?? data?['points'] ?? 0;
        });

    if (!mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: EdgeInsets.zero,
        content: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2DD4BF), Color(0xFF14B8A6)],
            ),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Success icon
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: Color(0xFF2DD4BF),
                  size: 64,
                ),
              ),
              const SizedBox(height: 20),

              // Title
              Text(
                type == 'recyclable'
                    ? 'Recycling Complete! 🎉'
                    : 'Disposal Complete! ✅',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),

              // Message
              Text(
                type == 'recyclable'
                    ? 'Thank you for helping the environment!'
                    : 'Item disposed successfully!',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white.withOpacity(0.9),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Points card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Points Earned',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '+15',
                          style: const TextStyle(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2DD4BF),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2DD4BF).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'POINTS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF2DD4BF),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total This Month:',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '$points',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2DD4BF),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // OK button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF2DD4BF),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Awesome!',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showWaitingForDisposalDialog(
    String binId,
    String type,
    Map<String, dynamic> bin,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    String currentStep = 'ready';
    bool completed = false;
    bool hasReceivedData = false;
    Timer? timeoutTimer;

    final statusRef = FirebaseDatabase.instance.ref('bins/$binId/status');
    StreamSubscription? subscription;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        // Initialize timeout timer (10 seconds)
        timeoutTimer = Timer(const Duration(seconds: 10), () {
          if (!hasReceivedData && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  '⚠️ Bin not responding yet. If the lid stays closed, cancel and rescan once the bin is online.',
                ),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 5),
              ),
            );
          }
        });

        return StatefulBuilder(
          builder: (context, setState) {
            subscription = statusRef.onValue.listen(
              (event) async {
                hasReceivedData = true;

                final status = event.snapshot.value?.toString() ?? '';

                if (!mounted) return;

                setState(() {
                  if (status == 'open') {
                    currentStep = 'open';
                  } else if (status == 'closed') {
                    currentStep = 'closed';
                  } else if (status == 'disposal_confirmed') {
                    currentStep = 'confirmed';
                    completed = true;
                  }
                });

                if (status == 'disposal_confirmed') {
                  await subscription?.cancel();
                  timeoutTimer?.cancel();

                  // DisposalService will handle the actual points awarding
                  // Just wait for confirmation animation
                  await Future.delayed(const Duration(milliseconds: 1500));

                  if (!mounted) return;
                  Navigator.of(dialogContext).pop();

                  // Get updated points
                  final points = await FirebaseFirestore.instance
                      .collection('users')
                      .doc(user?.uid)
                      .get()
                      .then((snap) {
                        final data = snap.data();
                        return data?['pointsMonthly'] ?? data?['points'] ?? 0;
                      });

                  if (!mounted) return;

                  // Show success popup dialog
                  await showDialog(
                    context: context,
                    barrierDismissible: false,
                    builder: (context) => AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      contentPadding: EdgeInsets.zero,
                      content: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF2DD4BF), Color(0xFF14B8A6)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Success icon
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_circle,
                                color: Color(0xFF2DD4BF),
                                size: 64,
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Title
                            Text(
                              type == 'recyclable'
                                  ? 'Recycling Complete! 🎉'
                                  : 'Disposal Complete! ✅',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),

                            // Message
                            Text(
                              type == 'recyclable'
                                  ? 'Thank you for helping the environment!'
                                  : 'Item disposed successfully!',
                              style: TextStyle(
                                fontSize: 16,
                                color: Colors.white.withOpacity(0.9),
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),

                            // Points card
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'Points Earned',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '+15',
                                        style: const TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF2DD4BF),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF2DD4BF,
                                          ).withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                        child: const Text(
                                          'POINTS',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF2DD4BF),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  const Divider(),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'This Month:',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      Text(
                                        '$points',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF2DD4BF),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 24),

                            // OK button
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF2DD4BF),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Awesome!',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );

                  // Close scanner screen
                  if (mounted) Navigator.of(context).pop();
                }
              },
              onError: (error) {
                print('❌ Firebase listener error: $error'); // DEBUG
              },
            );

            return WillPopScope(
              onWillPop: () async {
                await subscription?.cancel();
                timeoutTimer?.cancel();
                return true;
              },
              child: AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                contentPadding: const EdgeInsets.all(24),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2DD4BF).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.recycling,
                            color: Color(0xFF2DD4BF),
                            size: 32,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                type == 'recyclable'
                                    ? 'Recycling in Progress'
                                    : 'Disposal in Progress',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                bin['location'] ?? binId,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Progress Steps
                    _buildProgressStep(
                      icon: Icons.qr_code_scanner,
                      title: 'QR Scanned',
                      isActive: true,
                      isCompleted: true,
                    ),
                    _buildProgressConnector(
                      isCompleted: currentStep != 'ready',
                    ),
                    _buildProgressStep(
                      icon: Icons.pan_tool,
                      title: '2. Wave Hand at Sensor',
                      subtitle: currentStep == 'ready'
                          ? 'Wave near the bin sensor...'
                          : 'Sensor activated ✓',
                      isActive: currentStep == 'ready',
                      isCompleted: currentStep != 'ready',
                    ),
                    _buildProgressConnector(
                      isCompleted:
                          currentStep == 'closed' || currentStep == 'confirmed',
                    ),
                    _buildProgressStep(
                      icon: Icons.delete_outline,
                      title: '3. Throw Waste in Bin',
                      subtitle: currentStep == 'open'
                          ? 'Lid is OPEN - dispose now!'
                          : currentStep == 'closed'
                          ? 'Lid closed ✓'
                          : 'Waiting for lid...',
                      isActive: currentStep == 'open',
                      isCompleted:
                          currentStep == 'closed' || currentStep == 'confirmed',
                    ),
                    _buildProgressConnector(isCompleted: completed),
                    _buildProgressStep(
                      icon: Icons.check_circle,
                      title: completed
                          ? '4. Complete! +15 Points 🎉'
                          : '4. Detecting Disposal...',
                      subtitle: completed ? 'Reward credited!' : null,
                      isActive: currentStep == 'closed',
                      isCompleted: completed,
                    ),

                    if (!completed) ...[
                      const SizedBox(height: 24),
                      Text(
                        'Please follow the steps above',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[600],
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  if (!completed)
                    TextButton(
                      onPressed: () async {
                        await subscription?.cancel();
                        timeoutTimer?.cancel();
                        Navigator.of(dialogContext).pop();
                      },
                      child: const Text('Cancel'),
                    ),
                  if (!completed && currentStep == 'ready')
                    ElevatedButton(
                      onPressed: () async {
                        // Manual bypass - complete immediately
                        await subscription?.cancel();
                        timeoutTimer?.cancel();

                        // Record the disposal
                        await FirebaseFirestore.instance
                            .collection('disposals')
                            .add({
                              'userId': user?.uid,
                              'binId': binId,
                              'binLocation': bin['location'],
                              'binType': bin['binType'] ?? bin['type'],
                              'itemType': type,
                              'timestamp': FieldValue.serverTimestamp(),
                              'status': 'completed_manual',
                              'source': 'manual_app',
                              'points': 15,
                            });

                        // Award points for completed disposal
                        if (user != null) {
                          final userService = UserService();
                          await userService.addPoints(
                            user.uid,
                            15,
                            reason: 'Disposal at $binId',
                          );
                        }

                        Navigator.of(dialogContext).pop();

                        final points = await FirebaseFirestore.instance
                            .collection('users')
                            .doc(user?.uid)
                            .get()
                            .then((snap) {
                              final data = snap.data();
                              return data?['pointsMonthly'] ??
                                  data?['points'] ??
                                  0;
                            });

                        if (!mounted) return;

                        // Show success
                        await showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (context) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            title: const Text('✓ Disposal Recorded!'),
                            content: Text(
                              'You earned 15 points!\nThis Month: $points points',
                            ),
                            actions: [
                              ElevatedButton(
                                onPressed: () => Navigator.of(context).pop(),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF2DD4BF),
                                ),
                                child: const Text('OK'),
                              ),
                            ],
                          ),
                        );

                        if (mounted) Navigator.of(context).pop();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2DD4BF),
                      ),
                      child: const Text('I Already Disposed ✓'),
                    ),
                ],
              ),
            );
          },
        );
      },
    );

    // Auto-cancel after 60 seconds
    Future.delayed(const Duration(seconds: 60), () async {
      await subscription?.cancel();
      timeoutTimer?.cancel();
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('⏱️ Recycling timeout. Please try again.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    });
  }

  Widget _buildProgressStep({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool isActive,
    required bool isCompleted,
  }) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isCompleted
                ? const Color(0xFF2DD4BF)
                : isActive
                ? const Color(0xFF2DD4BF).withOpacity(0.2)
                : Colors.grey[200],
            shape: BoxShape.circle,
          ),
          child: Icon(
            isCompleted ? Icons.check : icon,
            color: isCompleted
                ? Colors.white
                : isActive
                ? const Color(0xFF2DD4BF)
                : Colors.grey[400],
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isActive || isCompleted
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: isCompleted || isActive ? Colors.black87 : Colors.grey,
                ),
              ),
              if (subtitle != null && isActive)
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                ),
            ],
          ),
        ),
        if (isActive && !isCompleted)
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF2DD4BF)),
            ),
          ),
      ],
    );
  }

  Widget _buildProgressConnector({required bool isCompleted}) {
    return Container(
      margin: const EdgeInsets.only(left: 20, top: 4, bottom: 4),
      width: 2,
      height: 24,
      color: isCompleted ? const Color(0xFF2DD4BF) : Colors.grey[300],
    );
  }

  void _rescanQR() {
    setState(() {
      _lastBinId = null;
      _lastBin = null;
      _error = null;
      _handling = false;
    });
    // The scanner is always active, so just clear the state
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Scanner ready - you can scan any QR code (same or different)',
        ),
        backgroundColor: Color(0xFF2DD4BF),
        duration: Duration(seconds: 2),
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
        title: Text(
          _showScanner ? 'Scan $_selectedBinType Bin' : 'Select Bin Type',
        ),
        centerTitle: true,
        elevation: 0,
        leading: _showScanner
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  setState(() {
                    _showScanner = false;
                    _selectedBinType = null;
                  });
                },
              )
            : null,
      ),
      body: _showScanner ? _buildScannerView() : _buildBinTypeSelection(),
    );
  }

  Widget _buildBinTypeSelection() {
    return Column(
      children: [
        const SizedBox(height: 24),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            'Select the type of bin you want to use',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 32),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildBinTypeCard(
                  icon: Icons.water_drop,
                  title: 'Plastic',
                  subtitle: 'Bottles, containers, packaging',
                  color: const Color(0xFF3B82F6),
                  onTap: () => _selectBinType('Plastic'),
                ),
                const SizedBox(height: 16),
                _buildBinTypeCard(
                  icon: Icons.description,
                  title: 'Paper',
                  subtitle: 'Cardboard, newspapers, magazines',
                  color: const Color(0xFFF59E0B),
                  onTap: () => _selectBinType('Paper'),
                ),
                const SizedBox(height: 16),
                _buildBinTypeCard(
                  icon: Icons.build,
                  title: 'Metal',
                  subtitle: 'Cans, aluminum, steel',
                  color: const Color(0xFF6B7280),
                  onTap: () => _selectBinType('Metal'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBinTypeCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 20),
          ],
        ),
      ),
    );
  }

  void _selectBinType(String binType) {
    setState(() {
      _selectedBinType = binType;
      _showScanner = true;
    });
  }

  Widget _buildScannerView() {
    return Column(
      children: [
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0),
          child: const Text(
            'Align the QR code within the frame to scan the bin.',
            style: TextStyle(color: Colors.white, fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 16),
        if (_lastBinId != null)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.location_on,
                  color: Color(0xFF2DD4BF),
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Current Bin: $_lastBinId\n${_lastBin?['location'] ?? 'Unknown location'}',
                    style: const TextStyle(
                      color: Color(0xFF2DD4BF),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_lastBinId != null) const SizedBox(height: 12),
        if (_lastBinId != null)
          ElevatedButton.icon(
            onPressed: _rescanQR,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.9),
              foregroundColor: const Color(0xFF2DD4BF),
            ),
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Rescan QR'),
          ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  MobileScanner(
                    controller: _scannerController,
                    onDetect: _onDetect,
                  ),
                  if (_handling)
                    const Positioned.fill(
                      child: ColoredBox(
                        color: Color(0x99000000),
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ),
                    ),
                  if (_error != null)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.white),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _ConfirmTypeSheet extends StatelessWidget {
  final String binId;
  final Map<String, dynamic> bin;
  const _ConfirmTypeSheet({required this.binId, required this.bin});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Bin: $binId',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Location: ${bin['location'] ?? 'Unknown'}\nType: ${bin['binType'] ?? bin['type'] ?? 'Unknown'}',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 16),
          const Text(
            'What are you disposing?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.pop(context, 'recyclable'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2DD4BF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: const Icon(Icons.recycling),
              label: const Text('Recyclable'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}
