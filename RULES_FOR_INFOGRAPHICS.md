# 🔧 Rules Setup for Infographics - Quick Guide

## ✅ You Need to Update 2 Rules in Firebase Console

---

## 1️⃣ Firestore Rules (for database access)

### Go to:
Firebase Console → **Firestore Database** → **Rules** tab

### Add these lines before the closing `}`:
```javascript
// Education infographics - anyone authenticated can read
match /education_infographics/{infoId} {
  allow read: if isAuthenticated();
  allow write: if isAdmin(); // Only admins can add/edit infographics
}
```

**Or copy the complete updated rules from FIREBASE_SETUP_GUIDE.md (Step 1, lines 36-117)**

---

## 2️⃣ Storage Rules (for image access) - **THIS IS THE MAIN ONE!**

### Go to:
Firebase Console → **Storage** → **Rules** tab

### Replace everything with:
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read: if true;  // ✅ Public read for infographics
      allow write: if request.auth != null;
    }
  }
}
```

### Click **Publish**

---

## 🎯 Quick Steps Summary:

1. **Go to Firebase Console**: https://console.firebase.google.com/
2. **Select project**: ecotrack-38a32
3. **Go to Storage** → Rules tab
4. **Paste the Storage rules above**
5. **Click Publish**
6. **Go to Firestore Database** → Rules tab (optional but recommended)
7. **Add the education_infographics rules** (or copy full rules from guide)
8. **Click Publish**
9. **Restart your Flutter app**

---

## ❓ Why Do You Need These Rules?

### Firestore Rules:
- Allows authenticated users to READ infographics from the database
- Prevents unauthorized users from accessing your app data

### Storage Rules (MOST IMPORTANT):
- Allows ANYONE to view/download images (public read)
- Without this, your infographic images will be blocked
- Your image URL won't load in the app without public read access

---

## 🐛 Current Problem:

Your image URL is valid:
```
https://firebasestorage.googleapis.com/.../recycle%20guide.jpg?alt=media&token=...
```

But Firebase Storage might be blocking access because rules aren't set to allow public reading.

---

## ✅ After Updating Rules:

1. **Wait 1-2 minutes** for rules to propagate
2. **Add the infographic to Firestore** (see MANUAL_ADD_INFOGRAPHIC.md)
3. **Restart your Flutter app completely**
4. **Go to Education → Infographics tab**
5. **Images should load!** 🎉

---

## 🔍 How to Check if Rules Are Working:

### Test the image URL in your browser:
1. Copy your image URL:
   ```
   https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.firebasestorage.app/o/recycle%20guide.jpg?alt=media&token=0e322d6a-dfa1-453e-b8c6-385c4a042030
   ```
2. Paste it in a new browser tab
3. **Before Storage rules**: You'll see "Permission denied" or 403 error
4. **After Storage rules**: You'll see the image! ✅

---

## 📋 Priority Order:

1. **FIRST**: Update Storage rules (this is why images don't show!)
2. **SECOND**: Add document to Firestore `education_infographics` collection
3. **THIRD**: Restart app and test

---

**Need help?** The full guide is in FIREBASE_SETUP_GUIDE.md (Step 2.5 for Storage rules)
