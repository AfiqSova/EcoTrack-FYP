# 🔧 Troubleshooting: No Images Showing in Infographics Tab

## Quick Diagnosis Checklist

Follow these steps in order to find the problem:

---

## ✅ Step 1: Check Firebase Storage

### Did you upload images to Firebase Storage?

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select project: **ecotrack-38a32**
3. Click **Storage** in left sidebar
4. Do you see any uploaded images?

**If NO** → You need to upload images first:
- Click **Upload File** button
- Select image files (PNG, JPG)
- Wait for upload to complete
- Continue to Step 2

**If YES** → Continue to Step 2

---

## ✅ Step 2: Get Image URLs from Firebase Storage

For each uploaded image:

1. In Firebase Storage, click on the image file
2. In the right panel, find the section that says **"File location"**
3. Look for the **"Download URL"** or **"Token"** section
4. Click **"Create access token"** if there's no URL showing
5. Copy the full URL (should look like this):
   ```
   https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.appspot.com/o/your-image.png?alt=media&token=abc123...
   ```

**Important:** The URL MUST include `?alt=media&token=...` at the end!

---

## ✅ Step 3: Check Firestore Collection

### Does the collection exist?

1. Go to Firebase Console → **Firestore Database** → **Data** tab
2. Look for a collection named: `education_infographics`

**If NO** → Create the collection:
- Click **"+ Start collection"**
- Collection ID: `education_infographics`
- Continue to Step 4

**If YES** → Continue to Step 4

---

## ✅ Step 4: Add Documents to Firestore

### Create at least one document:

1. In `education_infographics` collection, click **"+ Add document"**
2. Document ID: Leave as **Auto-ID** (or name it `test_1`)
3. Add these fields:

```
Field: order
Type: number
Value: 1
```

```
Field: title  
Type: string
Value: Test Infographic
```

```
Field: imageUrl
Type: string
Value: [PASTE THE FULL URL FROM STEP 2 HERE]
```

Example of a complete document:
```
order: 1
title: "Recycling Guide"
imageUrl: "https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.appspot.com/o/infographics%2Frecycling.png?alt=media&token=12345678-abcd-1234-abcd-123456789abc"
```

4. Click **Save**

---

## ✅ Step 5: Check Firebase Storage Rules

### Make sure images are publicly readable:

1. Go to Firebase Console → **Storage** → **Rules** tab
2. Check if rules allow reading:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read: if true;  // ✅ This allows public reading
      allow write: if request.auth != null;
    }
  }
}
```

3. If different, update to the above rules
4. Click **Publish**

---

## ✅ Step 6: Restart Your App

1. **Stop the app** completely (Ctrl+C in terminal or stop in VS Code)
2. **Hot restart won't work** - you need a full restart
3. Run again:
   ```bash
   flutter run
   ```
4. Navigate to **Education screen** → **Infographics tab**

---

## 🐛 Common Issues & Fixes

### Issue 1: "No images showing, just empty grid"

**Possible causes:**
- ❌ No documents in Firestore collection
- ❌ Collection name spelled wrong (must be exact: `education_infographics`)

**Fix:**
- Verify collection exists in Firestore
- Check spelling: `education_infographics` (with underscore, not hyphen!)
- Add at least one document with proper fields

---

### Issue 2: "Gray boxes with camera icon"

**Possible causes:**
- ❌ `imageUrl` field is empty or missing
- ❌ URL is incorrect or incomplete
- ❌ Image file was deleted from Storage

**Fix:**
- Check document has `imageUrl` field (exact spelling!)
- Verify URL starts with `https://firebasestorage.googleapis.com/`
- Verify URL ends with `?alt=media&token=...`
- Make sure image still exists in Firebase Storage

---

### Issue 3: "Loading spinner forever"

**Possible causes:**
- ❌ No internet connection
- ❌ Firebase initialization failed
- ❌ Storage rules blocking access

**Fix:**
- Check device internet connection
- Update Storage rules to allow public read (see Step 5)
- Check Firebase Console for any errors

---

### Issue 4: "Images in wrong order"

**Possible cause:**
- ❌ `order` field is missing or wrong type

**Fix:**
- Each document needs `order` field
- Must be type `number` (not string!)
- Values: 1, 2, 3, 4, etc.

---

## 🧪 Test with Sample Image URLs

If you don't have images yet, test with these free public URLs:

```javascript
// In Firestore, create test documents:

Document 1:
{
  order: 1,
  title: "Plastic Recycling",
  imageUrl: "https://images.unsplash.com/photo-1532996122724-e3c354a0b15b?w=800"
}

Document 2:
{
  order: 2,
  title: "Recycle Symbol",
  imageUrl: "https://images.unsplash.com/photo-1611284446314-60a58ac0deb9?w=800"
}

Document 3:
{
  order: 3,
  title: "Eco Friendly",
  imageUrl: "https://images.unsplash.com/photo-1542601906990-b4d3fb778b09?w=800"
}
```

If these show up → Your code works! You just need to replace with your Firebase Storage URLs.

If these DON'T show → Problem is with the app code, not Firebase.

---

## 📱 Check App Logs

Run the app with logs visible:

```bash
flutter run
```

Then go to Education → Infographics tab and look for errors like:

- ❌ `Failed to load network image` → URL is wrong
- ❌ `permission-denied` → Storage rules problem
- ❌ `FirebaseException` → Collection doesn't exist

---

## 🔍 Manual Verification Script

Run this to check your Firestore data:

```bash
# In your project folder
dart run check_infographics.dart
```

This will show:
- ✅ How many documents exist
- ✅ What fields each document has
- ⚠️  Any missing or invalid data

---

## 📝 Quick Fix Checklist

Go through this list:

- [ ] Images uploaded to Firebase Storage
- [ ] Got download URLs from Storage (with `?alt=media&token=...`)
- [ ] Collection `education_infographics` exists in Firestore
- [ ] At least 1 document exists in collection
- [ ] Document has field `order` (type: number)
- [ ] Document has field `title` (type: string)
- [ ] Document has field `imageUrl` (type: string with full URL)
- [ ] Storage rules allow public read
- [ ] App fully restarted (not just hot reload)
- [ ] Internet connection working on device

---

## 🎯 Still Not Working?

### Share this information:

1. **Screenshot** of Firestore collection showing documents
2. **Screenshot** of one document's fields and values
3. **Screenshot** of app showing empty infographics tab
4. **Error messages** from terminal/console

### Or verify these details:

```
Collection name: ___________________
Number of documents: _______________
Example imageUrl: __________________
Device has internet? Yes / No
Storage rules published? Yes / No
App fully restarted? Yes / No
```

---

## 💡 Pro Tips

1. **Always test with sample URLs first** (like Unsplash) to verify app works
2. **Start with ONE image** - don't try to upload 10 at once
3. **Check Firebase Console** regularly while testing
4. **Use Chrome DevTools** to see network requests
5. **Check quotas** - Free Firebase has limits on storage/bandwidth

---

## ✅ Success Criteria

You'll know it works when:
- ✅ Grid shows images (not gray boxes)
- ✅ Images have titles at bottom
- ✅ Images appear in correct order (1, 2, 3...)
- ✅ Images load within 2-3 seconds

---

**Need more help?** Share screenshots of:
1. Firebase Storage (showing uploaded files)
2. Firestore collection (showing documents)
3. One Firestore document (showing all fields)
4. App screen (showing empty/broken infographics)
