# Google Maps Setup Guide for EcoTrack

## Overview
The Bin Locator feature requires Google Maps API keys for Android and iOS.

## Prerequisites
- Google Cloud Platform account
- Billing enabled on your Google Cloud project

## Setup Steps

### 1. Get Google Maps API Key

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select existing project
3. Enable the following APIs:
   - Maps SDK for Android
   - Maps SDK for iOS
   - Geolocation API
4. Go to **APIs & Services > Credentials**
5. Click **Create Credentials > API Key**
6. Copy the API key

### 2. Configure Android

**File: `android/app/src/main/AndroidManifest.xml`**

Add inside `<application>` tag (before `</application>`):

```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="YOUR_ANDROID_API_KEY_HERE"/>
```

**File: `android/app/build.gradle`**

Ensure minSdkVersion is at least 21:

```gradle
defaultConfig {
    minSdkVersion 21
    // ... other settings
}
```

### 3. Configure iOS

**File: `ios/Runner/AppDelegate.swift`**

Add import and setup:

```swift
import UIKit
import Flutter
import GoogleMaps  // Add this import

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("YOUR_IOS_API_KEY_HERE")  // Add this line
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
```

**File: `ios/Runner/Info.plist`**

Add location permissions:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>EcoTrack needs your location to show nearby recycling bins</string>
<key>NSLocationAlwaysUsageDescription</key>
<string>EcoTrack uses your location to help you find recycling bins</string>
```

### 4. Configure Permissions (Already Added)

The app already has permission_handler package configured. Permissions are requested at runtime.

### 5. Add Bin Locations to Firestore

For the map to show bins, add latitude and longitude to your bins collection:

**Firestore Collection: `bins`**

```javascript
{
  "binId": "BIN-001",
  "type": "recyclable",
  "location": "Library Block A",
  "status": "empty",
  "latitude": 3.1390,   // Add this
  "longitude": 101.6869  // Add this
}
```

## Testing

1. **Emulator Testing**:
   - Android: Set mock location in emulator settings
   - iOS: Use simulator location feature

2. **Real Device Testing**:
   - Grant location permissions when prompted
   - Ensure GPS is enabled
   - Test outdoors for best GPS accuracy

## Troubleshooting

### Map shows blank/gray screen
- Verify API key is correct
- Ensure billing is enabled on Google Cloud
- Check that Maps SDK for Android/iOS is enabled
- Rebuild the app after adding API keys

### Location permission denied
- Check app settings and grant location permission
- On Android, ensure location services are enabled
- On iOS, grant "While Using App" permission

### No bins showing on map
- Verify bins in Firestore have `latitude` and `longitude` fields
- Check Firestore rules allow read access to `bins` collection
- Use Firebase console to verify data structure

## Production Deployment

1. **Restrict API Keys**:
   - In Google Cloud Console, add application restrictions
   - For Android: Add package name and SHA-1 fingerprint
   - For iOS: Add bundle identifier

2. **Monitor Usage**:
   - Set up billing alerts
   - Monitor API usage in Google Cloud Console

## Cost Information

- Google Maps Platform offers $200 free credit monthly
- Most small-medium apps stay within free tier
- See [pricing details](https://cloud.google.com/maps-platform/pricing)

## Support

For issues, check:
- [Google Maps Flutter Plugin Documentation](https://pub.dev/packages/google_maps_flutter)
- [Geolocator Plugin Documentation](https://pub.dev/packages/geolocator)
- [Firebase Documentation](https://firebase.google.com/docs)
