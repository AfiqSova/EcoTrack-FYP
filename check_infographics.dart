import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  print('🔍 Checking education_infographics collection...\n');

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final snapshot = await FirebaseFirestore.instance
      .collection('education_infographics')
      .get();

  if (snapshot.docs.isEmpty) {
    print('❌ No documents found in education_infographics collection!');
    print('\n📝 TO FIX:');
    print('1. Go to Firebase Console → Firestore Database');
    print('2. Create collection: education_infographics');
    print('3. Add documents with fields: order, title, imageUrl');
    print('\nSee INFOGRAPHICS_SETUP_GUIDE.md for detailed steps.');
  } else {
    print('✅ Found ${snapshot.docs.length} infographic(s):\n');

    for (var doc in snapshot.docs) {
      final data = doc.data();
      print('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
      print('Document ID: ${doc.id}');
      print('Order: ${data['order'] ?? 'MISSING'}');
      print('Title: ${data['title'] ?? 'MISSING'}');
      print('ImageUrl: ${data['imageUrl'] ?? 'MISSING'}');
      print('Description: ${data['description'] ?? '(none)'}');

      // Check if imageUrl is valid
      final url = data['imageUrl'] as String?;
      if (url == null || url.isEmpty) {
        print('⚠️  WARNING: imageUrl is missing or empty!');
      } else if (!url.startsWith('http')) {
        print('⚠️  WARNING: imageUrl does not start with http!');
      } else {
        print('✅ ImageUrl looks valid');
      }
      print('');
    }
  }

  print('\n✅ Check complete!');
}
