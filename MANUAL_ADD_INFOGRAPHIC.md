# 🎯 Manual Steps to Add Your Infographic

## You have the image URL:
```
https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.firebasestorage.app/o/recycle%20guide.jpg?alt=media&token=0e322d6a-dfa1-453e-b8c6-385c4a042030
```

## ✅ Steps to Add to Firestore (Do this in Firebase Console):

### Step 1: Go to Firebase Console
1. Open: https://console.firebase.google.com/
2. Select project: **ecotrack-38a32**
3. Click **Firestore Database** in left menu
4. Click **Data** tab at the top

### Step 2: Create the Collection (if it doesn't exist)
1. If you see "Start collection" button, click it
2. **Collection ID**: Type exactly `education_infographics`
3. Click **Next**

### Step 3: Add Your First Document
1. **Document ID**: Leave as **Auto-ID** (or type `doc1`)
2. Click **Add field** and enter:

```
Field name: order
Type: number
Value: 1
```

3. Click **Add field** again:
```
Field name: title
Type: string
Value: Recycle Guide
```

4. Click **Add field** again:
```
Field name: imageUrl
Type: string
Value: https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.firebasestorage.app/o/recycle%20guide.jpg?alt=media&token=0e322d6a-dfa1-453e-b8c6-385c4a042030
```

5. Click **Add field** again (optional):
```
Field name: description
Type: string
Value: Complete recycling guide for students
```

6. Click **Save**

### Step 4: Restart Your App
1. In VS Code, stop the app completely (press Ctrl+C in terminal)
2. Run: `flutter run`
3. Go to **Education screen** → **Infographics tab**
4. You should see your image!

---

## 🖼️ Visual Example

Your Firestore document should look like this:

```
education_infographics
  └── doc1 (or auto-generated ID)
      ├── order: 1
      ├── title: "Recycle Guide"
      ├── imageUrl: "https://firebasestorage.googleapis.com/..."
      └── description: "Complete recycling guide for students"
```

---

## ✅ Quick Checklist:
- [ ] Opened Firebase Console
- [ ] Went to Firestore Database → Data
- [ ] Created collection: `education_infographics`
- [ ] Added document with fields: order, title, imageUrl
- [ ] Pasted the full URL in imageUrl field
- [ ] Clicked Save
- [ ] Restarted Flutter app
- [ ] Checked Education → Infographics tab

---

## 📱 What You Should See:

After restarting the app, go to:
1. Education screen (bottom navigation)
2. Infographics tab (middle tab)
3. You should see your "Recycle Guide" image in a grid!

---

## 🐛 If It Still Doesn't Show:

Check these:
1. **Collection name**: Must be exactly `education_infographics` (with underscore!)
2. **Field names**: Must be exact: `order`, `title`, `imageUrl` (case-sensitive!)
3. **Field types**: `order` must be **number**, others must be **string**
4. **Full URL**: Make sure you pasted the complete URL with `?alt=media&token=...`
5. **App restarted**: Must fully restart, not just hot reload

---

## 🎉 Success Looks Like:

You'll see a 2-column grid with your recycling guide image, and "Recycle Guide" text at the bottom of the card.

---

**Need help?** Take screenshots of:
1. Your Firestore collection (showing the document)
2. The document fields and values
3. The app screen (Education → Infographics tab)
