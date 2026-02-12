# EcoTrack - Quick Reference Guide

## 🚀 Getting Started

### Run the App
```bash
flutter run
```

### Install Dependencies
```bash
flutter pub get
```

### Check for Issues
```bash
flutter analyze
```

### Clean Build
```bash
flutter clean
flutter pub get
flutter run
```

---

## 📍 Google Maps Setup (REQUIRED FOR BIN LOCATOR)

### Android Configuration
**File**: `android/app/src/main/AndroidManifest.xml`

Add before `</application>`:
```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="YOUR_API_KEY_HERE"/>
```

### Get API Key
1. Go to https://console.cloud.google.com/
2. Enable "Maps SDK for Android"
3. Create API key under "Credentials"

---

## 🗄️ Firebase Firestore Collections

### bins (ADD COORDINATES FOR MAP)
```json
{
  "type": "recyclable",
  "location": "Library Block A",
  "status": "empty",
  "latitude": 3.1390,
  "longitude": 101.6869
}
```

### users
```json
{
  "email": "user@example.com",
  "idNumber": 100001,
  "points": 150,
  "role": "user"
}
```

### disposals
```json
{
  "userId": "abc123",
  "binId": "BIN-001",
  "itemType": "recyclable",
  "timestamp": "2025-10-27T10:30:00Z",
  "status": "completed"
}
```

### redemptions
```json
{
  "userId": "abc123",
  "rewardTitle": "Eco Bag",
  "pointsCost": 100,
  "status": "completed",
  "timestamp": "2025-10-27T11:00:00Z"
}
```

---

## 🎯 Common Tasks

### Add a New Bin to Map
1. Go to Firebase Console
2. Navigate to Firestore > bins collection
3. Add document with:
   - binId (e.g., "BIN-001")
   - type (e.g., "recyclable")
   - location (e.g., "Main Hall")
   - latitude (e.g., 3.1390)
   - longitude (e.g., 101.6869)
   - status (e.g., "empty")

### Test Reward Redemption
1. Sign in to app
2. Manually add points to user in Firestore:
   ```json
   users/{uid} { "points": 500 }
   ```
3. Go to Rewards tab > Rewards sub-tab
4. Redeem a reward
5. Verify points deducted

### Make User an Admin
1. Go to Firestore > users > {uid}
2. Update field: `"role": "admin"`
3. User will see Admin Dashboard on next login

---

## 🧪 Testing Checklist

### Before Demo:
- [ ] Google Maps API key configured
- [ ] At least 3 bins in Firestore with coordinates
- [ ] Test user with 500+ points
- [ ] Location permissions granted
- [ ] Internet connection active

### Test Scenarios:
1. **QR Scan**: Scan a bin QR code, confirm disposal type, earn points
2. **Reward**: Redeem a reward, verify points deducted
3. **Map**: Open bin locator, see bins on map, tap markers
4. **History**: View disposal history in Rewards tab
5. **Admin**: Login as admin, view dashboard

---

## 🐛 Troubleshooting

### Map shows blank screen
- Check API key is correct in AndroidManifest.xml
- Ensure billing enabled on Google Cloud
- Rebuild app: `flutter clean && flutter pub get && flutter run`

### No bins showing on map
- Verify bins have latitude and longitude in Firestore
- Check Firestore security rules allow reading bins
- Tap refresh button in map screen

### Points not updating
- Check internet connection
- Verify Firestore rules allow user updates
- Check Firebase console for errors

### Location permission denied
- Go to phone Settings > Apps > EcoTrack > Permissions
- Enable Location permission

---

## 📂 Key Files

### Main App Files
- `lib/main.dart` - App entry point, authentication
- `lib/main_navigation.dart` - Bottom navigation
- `lib/scan_qr_screen.dart` - QR scanning & point award
- `lib/rewards_screen.dart` - Rewards, history, leaderboard
- `lib/bin_locator_screen.dart` - Map with bin locations
- `lib/account_screen.dart` - User profile & settings
- `lib/admin_dashboard.dart` - Admin panel

### Services
- `lib/auth_service.dart` - Firebase authentication
- `lib/user_service.dart` - User profile & points
- `lib/arduino_service.dart` - ESP32 BLE communication

### Configuration
- `pubspec.yaml` - Dependencies
- `android/app/src/main/AndroidManifest.xml` - Android config
- `ios/Runner/Info.plist` - iOS config

---

## 📊 Point System

### Earning Points
- Base disposal: **10 points**
- Recyclable bonus: **+5 points** (total 15)

### Rewards Catalog
- Eco Bag: 100 points
- Water Bottle: 200 points
- Plant Kit: 300 points
- Eco Badge: 500 points

---

## 🔐 User Roles

### User (Default)
- Scan QR codes
- Earn points
- Redeem rewards
- View history
- Access bin locator

### Admin
- All user features
- View all bins
- View all users
- View disposal logs
- Reset bin status
- Reset user points

---

## 📱 Navigation Structure

```
Main Navigation (Bottom Bar)
├── Home - Dashboard with stats
├── Scan - QR code scanner
├── Rewards - Points, rewards, history, leaderboard
├── Education - Tips, infographics, quiz
└── Account - Profile & settings
    └── Bin Locator - Map view (NEW!)
```

---

## 🎓 For Thesis Demo

### Recommended Demo Flow:
1. **Login** - Show authentication
2. **Home** - Show dashboard and stats
3. **QR Scan** - Demo disposal and point earning
4. **Rewards** - Show points and redeem something
5. **Map** - Open bin locator, show GPS integration
6. **Education** - Quick look at educational content
7. **Admin** - Login as admin, show management features

### Key Points to Highlight:
- ✅ Complete feature set (100%)
- ✅ Real-time Firebase integration
- ✅ Gamification system
- ✅ GPS/Map integration
- ✅ Hardware integration (ESP32)
- ✅ Admin management
- ✅ Educational component

---

## 💡 Pro Tips

1. **Always test on real device** for GPS accuracy
2. **Keep Firebase console open** during demo for live data
3. **Have backup coordinates** if GPS fails
4. **Test all features** before presentation
5. **Prepare sample data** in advance

---

## 📞 Support Resources

- Flutter Docs: https://flutter.dev/docs
- Firebase Docs: https://firebase.google.com/docs
- Google Maps Flutter: https://pub.dev/packages/google_maps_flutter
- Stack Overflow: flutter + firebase tags

---

**Last Updated**: October 27, 2025
**App Version**: 1.0.0
**Status**: ✅ Production Ready
