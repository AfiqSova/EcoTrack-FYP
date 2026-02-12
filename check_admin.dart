// Quick script to verify admin role
// Run with: dart run check_admin.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  print('🔍 Checking admin users...\n');

  // Get all users
  final users = await FirebaseFirestore.instance.collection('users').get();

  print('Total users: ${users.docs.length}\n');

  for (var doc in users.docs) {
    final data = doc.data();
    final role = data['role'] ?? 'user';
    final email = data['email'] ?? 'No email';
    final name = data['name'] ?? 'No name';

    if (role == 'admin') {
      print('✅ ADMIN FOUND:');
      print('   Email: $email');
      print('   Name: $name');
      print('   UID: ${doc.id}');
      print('');
    }
  }

  print('\n✅ Check complete!');
  print(
    'If no admins found, manually add "role: admin" to your user in Firestore.',
  );
}
