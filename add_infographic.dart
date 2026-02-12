import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  print('📊 Adding infographics to Firestore...\n');

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final collection = FirebaseFirestore.instance.collection(
    'education_infographics',
  );

  // Add your first infographic
  await collection.add({
    'order': 1,
    'title': 'Recycle Guide',
    'imageUrl':
        'https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.firebasestorage.app/o/recycle%20guide.jpg?alt=media&token=0e322d6a-dfa1-453e-b8c6-385c4a042030',
    'description': 'Complete recycling guide for students',
  });

  print('✅ Successfully added "Recycle Guide" infographic!');

  // Verify it was added
  final snapshot = await collection.get();
  print('📊 Total infographics in database: ${snapshot.docs.length}');

  print('\n🎉 Done! Restart your app to see the image.');
  print('   Go to: Education Screen → Infographics Tab');
}
