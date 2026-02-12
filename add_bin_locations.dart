// Run this script to add latitude and longitude to your bins in Firestore
// Usage: dart add_bin_locations.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'lib/firebase_options.dart';

void main() async {
  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final firestore = FirebaseFirestore.instance;

  // Sample coordinates for UiTM Puncak Alam (adjust these to your actual bin locations)
  final binLocations = {
    'bin_001': {
      'latitude': 3.2277, // Plastic bin - Faculty Building A
      'longitude': 101.6526,
      'location': 'Faculty Building A - Main Entrance',
      'type': 'recyclable',
      'binType': 'Plastic',
    },
    'bin_002': {
      'latitude': 3.2285, // Paper bin - Library
      'longitude': 101.6535,
      'location': 'Library - Ground Floor',
      'type': 'recyclable',
      'binType': 'Paper',
    },
    'bin_003': {
      'latitude': 3.2270, // Metal bin - Cafeteria
      'longitude': 101.6520,
      'location': 'Cafeteria - Entrance Area',
      'type': 'recyclable',
      'binType': 'Metal',
    },
  };

  print('Adding location data to bins...\n');

  for (var entry in binLocations.entries) {
    try {
      await firestore
          .collection('bins')
          .doc(entry.key)
          .set(
            entry.value,
            SetOptions(merge: true), // Merge with existing data
          );
      print('✓ Updated ${entry.key}:');
      print('  Location: ${entry.value['location']}');
      print(
        '  Coordinates: ${entry.value['latitude']}, ${entry.value['longitude']}',
      );
      print('  Type: ${entry.value['binType']}\n');
    } catch (e) {
      print('✗ Error updating ${entry.key}: $e\n');
    }
  }

  print('Done! You can now see bins on the map.');
  print(
    '\nNote: The coordinates above are sample locations near UiTM Puncak Alam.',
  );
  print('You should update them to match your actual bin locations.');
}
