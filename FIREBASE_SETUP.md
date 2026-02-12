# Firebase Setup Instructions

## Current Issues Found

When running the app, these issues were detected:

1. ✅ **UI Overflow** - FIXED in code
2. ⚠️ **Firestore Permission Denied** - Needs Firebase console configuration
3. ⚠️ **Google Maps API Key Missing** - Needs Google Cloud configuration

---

## Fix Firestore Permissions

### Option 1: Update Rules in Firebase Console (Recommended for Production)

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project
3. Go to **Firestore Database** > **Rules**
4. Copy contents from `firestore.rules` file in project root
5. Click **Publish**

### Option 2: Enable Test Mode (For Development Only)

**⚠️ WARNING: This allows anyone to read/write your database!**

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if true;
    }
  }
}
```

**Use this ONLY for initial testing, then switch to proper rules!**

---

## Setup Google Maps API

### Step 1: Get API Key

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create new project or select existing
3. Enable these APIs:
   - Maps SDK for Android
   - Maps SDK for iOS
   - Geolocation API
4. Go to **APIs & Services > Credentials**
5. Click **Create Credentials > API Key**
6. Copy the API key

### Step 2: Add to Android Manifest

**File**: `android/app/src/main/AndroidManifest.xml`

Find the `<application>` tag and add this INSIDE it (before `</application>`):

```xml
<meta-data
    android:name="com.google.android.geo.API_KEY"
    android:value="YOUR_API_KEY_HERE"/>
```

**Example:**
```xml
<application
    android:label="ecotrack_warp"
    android:name="${applicationName}"
    android:icon="@mipmap/ic_launcher">
    
    <!-- Add this -->
    <meta-data
        android:name="com.google.android.geo.API_KEY"
        android:value="AIzaSyAaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQq"/>
    
    <activity
        android:name=".MainActivity"
        ...
```

### Step 3: Rebuild App

```bash
flutter clean
flutter pub get
flutter run
```

---

## Complete Setup Checklist

### Before First Run:

- [ ] Firebase project created
- [ ] `google-services.json` in `android/app/`
- [ ] `GoogleService-Info.plist` in `ios/Runner/`
- [ ] Firestore database created
- [ ] Firestore rules updated
- [ ] Authentication enabled (Email/Password)

### For Map Feature:

- [ ] Google Cloud project created
- [ ] Maps SDK for Android enabled
- [ ] API key created
- [ ] API key added to AndroidManifest.xml
- [ ] Billing enabled on Google Cloud (required for Maps)

### Test Data in Firestore:

Create these collections manually:

**bins** collection:
```json
{
  "type": "recyclable",
  "location": "Main Library",
  "status": "empty",
  "latitude": 3.1390,
  "longitude": 101.6869
}
```

**education_tips** (optional - has fallback):
```json
{
  "title": "Rinse before recycling",
  "body": "Clean containers to avoid contamination",
  "order": 1
}
```

---

## Testing Without Map

If you don't want to set up Google Maps immediately:

1. Simply don't tap "Bin Locator" in the Account screen
2. The app will work fine for all other features
3. When you do tap it, you'll see a friendly error message
4. Set up Maps API when ready

---

## Common Errors & Solutions

### "PERMISSION_DENIED: Missing or insufficient permissions"
**Solution**: Update Firestore rules in Firebase Console (see above)

### "API key not found"
**Solution**: Add Google Maps API key to AndroidManifest.xml (see above)

### "Lost connection to device"
**Solution**: App crashed - check Firebase and Maps setup

### Blank/gray map
**Solutions**:
- Verify API key is correct
- Ensure billing enabled on Google Cloud
- Check Maps SDK for Android is enabled
- Rebuild: `flutter clean && flutter run`

---

## Quick Test Commands

```bash
# Check for code issues
flutter analyze

# Clean build
flutter clean
flutter pub get

# Run on connected device
flutter run

# Run on specific device
flutter devices
flutter run -d DEVICE_ID
```

---

## Firebase Console Quick Links

After setup, bookmark these:

- Authentication: `https://console.firebase.google.com/project/YOUR_PROJECT/authentication/users`
- Firestore: `https://console.firebase.google.com/project/YOUR_PROJECT/firestore`
- Rules: `https://console.firebase.google.com/project/YOUR_PROJECT/firestore/rules`

---

## For Thesis Demo

### Minimal Setup (Core Features Only):
1. ✅ Firebase + Authentication
2. ✅ Firestore with test mode rules
3. ✅ Sample bins in Firestore (without coordinates)
4. ❌ Google Maps (can skip if needed)

### Full Setup (All Features):
1. ✅ Everything in minimal setup
2. ✅ Google Maps API key
3. ✅ Bins with latitude/longitude
4. ✅ Proper Firestore rules

**Recommendation**: Start with minimal setup to test core features, add Maps later.

---

## Need Help?

1. Check error messages in terminal
2. Look at Firebase console for authentication/database errors
3. Verify all configuration files are in place
4. Try `flutter clean` and rebuild
5. Check `QUICK_REFERENCE.md` for common tasks

---

**Note**: The app has been updated to handle missing Maps API gracefully. You can test all other features without Google Maps configured.
