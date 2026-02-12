// Simple test to add bin locations to Firestore
// Run: flutter run test_add_bins.dart (while app is running, use Firebase directly)


void main() async {
  // Copy and paste this code into Firebase Console > Firestore Database
  // Or use the Firebase Console to manually add these fields to your bins

  print('''
  
  Add these fields to your bins in Firebase Console:
  
  bin_001:
  - latitude: 3.2277
  - longitude: 101.6526
  - location: "Faculty Building A - Main Entrance"
  - type: "recyclable"
  - binType: "Plastic"
  
  bin_002:
  - latitude: 3.2285
  - longitude: 101.6535
  - location: "Library - Ground Floor"
  - type: "recyclable"
  - binType: "Paper"
  
  bin_003:
  - latitude: 3.2270
  - longitude: 101.6520
  - location: "Cafeteria - Entrance Area"
  - type: "recyclable"
  - binType: "Metal"
  
  Steps:
  1. Open Firebase Console: https://console.firebase.google.com
  2. Select your project
  3. Go to Firestore Database
  4. Find the 'bins' collection
  5. Click on bin_001, bin_002, bin_003
  6. Add the fields above to each document
  
  Or use this Firestore REST API approach (replace YOUR_PROJECT_ID):
  
  ''');
}
