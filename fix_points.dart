// Run this with: dart fix_points.dart
// Or add it as a temporary button in the app

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

void main() async {
  // Initialize Firebase first
  await Firebase.initializeApp();
  
  final db = FirebaseFirestore.instance;
  
  // Get all users
  final usersSnap = await db.collection('users').get();
  
  for (var userDoc in usersSnap.docs) {
    final points = userDoc.data()['points'] as int? ?? 0;
    
    // If points are negative, reset to 0
    if (points < 0) {
      print('Resetting ${userDoc.id} from $points to 0');
      await db.collection('users').doc(userDoc.id).update({'points': 0});
    }
  }
  
  print('Done! All negative points have been reset to 0.');
}
