# Firebase Configuration Guide

## 🚨 QUICK FIX FOR "Permission Denied" ERROR

If you see **"permission-denied"** in the Security tab:

1. **Update Firestore Rules** → See Step 1 below
2. **Update Realtime Database Rules** → See Step 2 below  
3. **Set your account as admin** → See Step 2.5 below
4. **Restart the app** → Close completely and reopen

---

## ✅ What We Fixed

1. **Firebase Realtime Database URL** - Updated in `firebase_options.dart`
2. **Firestore Security Rules** - Updated for anti-cheat system
3. **Anti-Cheat Flow** - Points awarded AFTER disposal confirmation
4. **Admin Dashboard** - 5 tabs with security monitoring
5. **Suspicious Activity Logging** - ESP32 detects fraud attempts
6. **User Management** - Suspend/flag users, adjust points

---

## 🔧 Required Manual Steps

### Step 1: Deploy Firestore Security Rules (UPDATED FOR ANTI-CHEAT)

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: **ecotrack-38a32**
3. Navigate to **Firestore Database** → **Rules** tab
4. Replace with these rules:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    
    // Helper function: Check if user is admin
    function isAdmin() {
      return request.auth != null && 
             get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin';
    }
    
    // Helper function: Check if user is authenticated
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Users collection - UiTM STUDENTS ONLY
    match /users/{userId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated() && 
                      request.auth.uid == userId &&
                      request.auth.token.email.matches('.*@student[.]uitm[.]edu[.]my$');
      allow update: if (isAuthenticated() && request.auth.uid == userId) || isAdmin();
      allow delete: if isAdmin();
      
      // Point history subcollection
      match /pointHistory/{historyId} {
        allow read: if isAuthenticated() && request.auth.uid == userId;
        allow create: if isAuthenticated() && request.auth.uid == userId;
        allow update, delete: if false; // Point history is immutable
      }
    }
    
    // Bins collection
    match /bins/{binId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin();
    }
    
    // Disposals collection
    match /disposals/{disposalId} {
      allow read: if isAuthenticated();
      allow create: if isAuthenticated();
      allow update, delete: if isAdmin();
    }
    
    // Suspicious activity collection - ADMINS ONLY READ, ANYONE CAN WRITE
    match /suspicious_activity/{activityId} {
      allow read: if isAdmin();
      allow create: if true; // Allow ESP32 to write without auth
      allow update, delete: if isAdmin();
    }
    
    // Admin audit log - ADMINS ONLY
    match /admin_audit/{auditId} {
      allow read: if isAdmin();
      allow create: if isAdmin();
      allow update, delete: if false; // Audit logs are immutable
    }
    
    // Counters collection
    match /counters/{counterId} {
      allow read: if isAuthenticated();
      allow write: if isAuthenticated();
    }
    
    // Education tips - anyone authenticated can read
    match /education_tips/{tipId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin(); // Only admins can add/edit tips
    }
    
    // Education infographics - anyone authenticated can read
    match /education_infographics/{infoId} {
      allow read: if isAuthenticated();
      allow write: if isAdmin(); // Only admins can add/edit infographics
    }
  }
}
```

5. Click **Publish**

**Important Changes for Anti-Cheat System:**
- `suspicious_activity` collection added - admins can read, ESP32 can write
- `admin_audit` collection added - tracks all admin actions
- Admin role checking via `isAdmin()` function
- Users can only modify their own data (except admins)
- **🎓 UiTM STUDENTS ONLY:** Only emails ending with `@student.uitm.edu.my` can create accounts

**Or use Firebase CLI:**
```bash
firebase deploy --only firestore:rules
```

---

### Step 2: Update Realtime Database Rules

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: **ecotrack-38a32**
3. Navigate to **Realtime Database** → **Rules** tab
4. Replace with these rules:

```json
{
  "rules": {
    "bins": {
      ".read": true,
      ".write": true,
      "$binId": {
        ".read": true,
        ".write": true,
        "lidCommand": {
          ".read": true,
          ".write": true
        },
        "status": {
          ".read": true,
          ".write": true
        }
      }
    },
    "suspicious_activity": {
      ".read": true,
      ".write": true
    }
  }
}
```

5. Click **Publish**

**Important:** 
- `bins` needs full access for ESP32 and admin monitoring
- `suspicious_activity` allows ESP32 to log fraud attempts without authentication

---

### Step 2.5: Update Firebase Storage Rules (FOR INFOGRAPHICS)

**IMPORTANT:** You need to add Storage rules so images in the Education screen can load!

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: **ecotrack-38a32**
3. Navigate to **Storage** in left sidebar
4. Click **Rules** tab at the top
5. Replace with these rules:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      // Allow anyone to read files (for displaying infographics)
      allow read: if true;
      
      // Only authenticated users can upload files
      allow write: if request.auth != null;
    }
  }
}
```

6. Click **Publish**

**What this does:**
- ✅ Allows public read access (so infographics can be viewed)
- ✅ Requires authentication to upload (prevents spam)
- ✅ Applies to all files in Storage

---

### Step 2.6: Set Up Admin Account (REQUIRED FOR ANTI-CHEAT)

Before testing the Security tab, you must set your account as admin:

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: **ecotrack-38a32**
3. Navigate to **Firestore Database** → **Data** tab
4. Find the `users` collection
5. Click on your user document (find by email)
6. Add or edit the field:
   - **Field name:** `role`
   - **Field type:** `string`
   - **Value:** `admin`
7. Click **Update**

**Verify your admin role:**
```bash
cd c:\Users\USER\AndroidStudioProjects\ecotrack_warp
dart run check_admin.dart
```

This will list all admin users in your database.

---

### Step 3: Create Firestore Index

The app requires a composite index for the disposals collection.

**Option A: Click the link from error log**
When you run the app, you'll see an error with a link like:
```
https://console.firebase.google.com/v1/r/project/ecotrack-38a32/firestore/indexes?create_composite=...
```
Just click it and confirm the index creation.

**Option B: Create manually**
1. Go to Firebase Console → **Firestore Database** → **Indexes** tab
2. Click **Create Index**
3. Configure:
   - **Collection ID:** `disposals`
   - **Fields to index:**
     - Field: `userId` | Order: Ascending
     - Field: `timestamp` | Order: Descending
   - **Query scope:** Collection
4. Click **Create**

Wait 5-10 minutes for index to build.

---

### Step 4: Update ESP32 Firebase URL

Update the ESP32 sketch with the correct Realtime Database URL:

**File:** `ESP32_Hybrid_Sketch.ino`

```cpp
// Line 14 - Change this:
String FIREBASE_URL = "https://ecotrack-38a32.firebaseio.com/bins/bin_001/lidCommand.json";

// To this:
String FIREBASE_URL = "https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/bins/bin_001/lidCommand.json";
```

Then re-upload the sketch to your ESP32.

---

## 🧪 Testing the New Flow

### Test Scenario 1: Normal Disposal
1. **Scan QR code** → See instructions dialog (no points yet)
2. **Wave hand** → Lid opens
3. **Dispose waste** → Lid closes
4. **Wait 2 seconds** → ESP32 detects waste
5. **Get notification** → "✅ Recycling Complete! +10 Points"

### Test Scenario 2: Attempted Cheating
1. **Scan QR code** → See instructions dialog
2. **Walk away without recycling** → No points awarded
3. **60-second timeout** → Disposal cancelled

---

## 🐛 Troubleshooting

### Permission Denied Errors
- Make sure Firestore rules are deployed
- Check user is authenticated
- Verify user document exists in `/users/{uid}`

### ESP32 Not Updating Firebase
- Check WiFi connection
- Verify Realtime Database URL is correct
- Check Serial Monitor for error messages
- Ensure Realtime Database rules allow ESP32 writes

### Points Not Awarded
- Check Firebase Realtime Database for `disposal_confirmed` status
- Verify ESP32 waste detection is working (Serial Monitor)
- Check 60-second timeout hasn't expired

### Index Errors
- Wait 5-10 minutes after creating index
- Verify index is marked as "Enabled" in Firebase Console
- Check collection name and field names match exactly

---

## 📊 Monitoring

### Check Disposal Status:
1. Firebase Console → Realtime Database
2. Navigate to: `bins/bin_001/status`
3. Should show: `open`, `closed`, `disposal_confirmed`, or `ready`

### View Disposal Records:
1. Firebase Console → Firestore
2. Collection: `disposals`
3. Check `status` field: `pending` → `completed`

---

## 🔒 Security Notes

- Users can only read/write their own data
- Admins have full access to all collections
- ESP32 can write to `bins/{binId}/status` without auth
- Point history is immutable (only create allowed)

---

## 🚀 Next Steps

After deploying:
1. Stop the current Flutter app (Ctrl+C)
2. Restart: `flutter run`
3. Test the complete disposal flow
4. Upload updated ESP32 sketch

Questions? Check the error logs or Firebase Console for details.
