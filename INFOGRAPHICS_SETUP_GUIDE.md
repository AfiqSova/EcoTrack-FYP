# 📊 Adding Infographics to EcoTrack

## Overview
This guide will help you add recycling and environmental infographics to the Education screen of your EcoTrack app.

---

## 🖼️ Recommended Infographic Topics

1. **Recycling Symbols Guide** - Explain plastic types (1-7) and recycling symbols
2. **Waste Segregation** - Show how to separate recyclables, compost, and trash
3. **Recycling Process Flow** - Visual journey of waste to new products
4. **Environmental Impact Stats** - Facts about recycling benefits (CO2 saved, trees saved)
5. **Do's and Don'ts** - Common mistakes in recycling
6. **Decomposition Timeline** - How long different materials take to break down

---

## 📥 Step 1: Find or Create Infographics

### Option A: Use Free Recycling Infographics
Download free recycling infographics from these sources:

1. **Canva** (https://www.canva.com)
   - Search: "recycling infographic", "waste management poster"
   - Free templates available with customization
   
2. **Freepik** (https://www.freepik.com)
   - Search: "recycling infographic free"
   - Download PNG/JPG format
   
3. **Pexels/Unsplash** (Free stock images)
   - Search: "recycling symbols", "waste segregation"
   
4. **Government Resources**
   - EPA (Environmental Protection Agency) - public domain images
   - Local waste management authority websites

### Option B: Create Custom Infographics
Use these tools:
- **Canva** - Easy drag-and-drop design
- **Adobe Express** - Professional templates
- **Piktochart** - Infographic-specific tool

### Suggested Dimensions
- **Portrait**: 800x1200px or 1080x1920px (Instagram Story format)
- **Square**: 1080x1080px (Instagram Post format)
- File size: Keep under 2MB for faster loading

---

## ☁️ Step 2: Upload to Firebase Storage

### Method 1: Firebase Console (Recommended)

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select project: **ecotrack-38a32**
3. Navigate to **Storage** in left sidebar
4. Click **Get Started** (if first time)
5. Accept default security rules
6. Click **Upload File** button
7. Select your infographic images
8. Wait for upload to complete
9. Click on each uploaded file
10. Copy the **Download URL** (looks like: `https://firebasestorage.googleapis.com/...`)

### Method 2: Firebase CLI

```bash
# Install Firebase CLI (if not already)
npm install -g firebase-tools

# Login
firebase login

# Initialize storage (if not already)
firebase init storage

# Upload files
firebase storage:upload ./infographics/recycling-symbols.png /infographics/recycling-symbols.png --project ecotrack-38a32
```

---

## 🗄️ Step 3: Add to Firestore Database

### Using Firebase Console

1. Go to **Firestore Database** → **Data** tab
2. Click **Start Collection**
3. Collection ID: `education_infographics`
4. Add documents with this structure:

#### Document 1: Recycling Symbols
```
order: 1
title: "Know Your Plastics"
imageUrl: "https://firebasestorage.googleapis.com/.../recycling-symbols.png"
description: "Guide to plastic recycling numbers"
```

#### Document 2: Waste Segregation
```
order: 2
title: "Sort Your Waste"
imageUrl: "https://firebasestorage.googleapis.com/.../waste-segregation.png"
description: "How to separate recyclables"
```

#### Document 3: Recycling Benefits
```
order: 3
title: "Why Recycle?"
imageUrl: "https://firebasestorage.googleapis.com/.../recycling-benefits.png"
description: "Environmental impact of recycling"
```

#### Document 4: Do's and Don'ts
```
order: 4
title: "Recycling Rules"
imageUrl: "https://firebasestorage.googleapis.com/.../dos-donts.png"
description: "Common recycling mistakes"
```

### Using Dart Script (Advanced)

Create `add_infographics.dart`:

```dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

void main() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  
  final infographics = [
    {
      'order': 1,
      'title': 'Know Your Plastics',
      'imageUrl': 'https://firebasestorage.googleapis.com/YOUR_URL_HERE',
      'description': 'Guide to plastic recycling numbers',
    },
    {
      'order': 2,
      'title': 'Sort Your Waste',
      'imageUrl': 'https://firebasestorage.googleapis.com/YOUR_URL_HERE',
      'description': 'How to separate recyclables',
    },
    // Add more...
  ];
  
  final collection = FirebaseFirestore.instance.collection('education_infographics');
  
  for (var info in infographics) {
    await collection.add(info);
    print('Added: ${info['title']}');
  }
  
  print('✅ All infographics added!');
}
```

Run with: `dart run add_infographics.dart`

---

## 🎨 Sample Infographic Content Ideas

### 1. Recycling Symbols Infographic
```
Title: "Plastic Recycling Numbers Explained"
Content:
- ♻️ 1 (PET) - Water bottles → RECYCLABLE
- ♻️ 2 (HDPE) - Milk jugs → RECYCLABLE
- ♻️ 3 (PVC) - Pipes → LIMITED
- ♻️ 4 (LDPE) - Plastic bags → CHECK LOCAL
- ♻️ 5 (PP) - Yogurt cups → RECYCLABLE
- ♻️ 6 (PS) - Styrofoam → RARELY
- ♻️ 7 (Other) - Mixed → CHECK
```

### 2. Waste Segregation Infographic
```
Title: "3 Bins, 3 Categories"
Content:
🟢 RECYCLABLES: Paper, cardboard, plastic bottles, metal cans
🟤 ORGANIC: Food scraps, yard waste, biodegradable
⚫ TRASH: Contaminated items, non-recyclables
```

### 3. Environmental Impact Stats
```
Title: "Every Recycle Counts!"
Content:
- 🌳 1 ton recycled paper = 17 trees saved
- 💧 Recycling aluminum saves 95% energy
- 🌍 Recycling reduces landfill waste by 75%
- ⚡ 1 recycled plastic bottle = energy for 60W bulb (3 hrs)
```

### 4. Common Mistakes
```
Title: "Don't Contaminate! ❌"
Content:
❌ Greasy pizza boxes → TRASH (oil contaminates)
❌ Plastic bags in bin → BRING TO STORE
❌ Broken glass → WRAP & TRASH
❌ Dirty containers → RINSE FIRST
✅ Clean, dry recyclables only!
```

---

## 🔒 Step 4: Update Firebase Security Rules

If you haven't already, ensure Storage rules allow reading:

### Go to Storage → Rules

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read: if true;  // Public read for infographics
      allow write: if request.auth != null;  // Only authenticated users can upload
    }
  }
}
```

---

## 🧪 Testing

1. **Run your app**:
   ```bash
   flutter run
   ```

2. **Navigate to Education screen** → **Infographics tab**

3. **Verify images load**:
   - Should see grid of infographic cards
   - Images should load from Firebase Storage
   - Titles should appear at bottom

4. **Test tap interaction** (if implemented):
   - Tap on infographic to view full size

---

## 🎯 Quick Start Example (Copy-Paste Ready)

### Sample Infographics to Add

1. **Download these free images** (or similar):
   - Recycling symbols chart
   - Waste bin color guide
   - Environmental statistics poster
   - Recycling process flowchart

2. **Upload to Firebase Storage**: `/infographics/` folder

3. **Add to Firestore** with this template:

```javascript
// In Firebase Console → Firestore → education_infographics collection

// Document 1
{
  order: 1,
  title: "Recycling Symbols",
  imageUrl: "https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.appspot.com/o/infographics%2Frecycling-symbols.png?alt=media",
  description: "Learn what each number means"
}

// Document 2
{
  order: 2,
  title: "Color-Coded Bins",
  imageUrl: "https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.appspot.com/o/infographics%2Fcolor-bins.png?alt=media",
  description: "Which bin for which waste?"
}

// Document 3
{
  order: 3,
  title: "Impact of Recycling",
  imageUrl: "https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.appspot.com/o/infographics%2Fimpact-stats.png?alt=media",
  description: "See the difference you make"
}

// Document 4
{
  order: 4,
  title: "Do's and Don'ts",
  imageUrl: "https://firebasestorage.googleapis.com/v0/b/ecotrack-38a32.appspot.com/o/infographics%2Fdos-donts.png?alt=media",
  description: "Avoid common mistakes"
}
```

---

## 🎨 UiTM Branding Suggestions

Since your app is for UiTM students, consider:

1. **Add UiTM logo** to corner of infographics
2. **Use UiTM colors**: Maroon and gold accents
3. **Include campus-specific info**: 
   - "UiTM Campus Recycling Locations"
   - "Shah Alam Campus Bin Locations"
4. **Student-focused messaging**:
   - "Join 40,000+ UiTM students going green!"
   - "Earn points while learning!"

---

## 📱 Enhancing the Infographics Tab

### Optional Code Enhancement

Add tap to view fullscreen:

```dart
// In lib/education_screen.dart, modify the infographic card onTap:

itemBuilder: (context, i) {
  final d = docs[i].data();
  final url = d['imageUrl'] as String?;
  final title = d['title'] as String? ?? '';
  final description = d['description'] as String? ?? '';
  
  return GestureDetector(
    onTap: () {
      // Show fullscreen dialog
      showDialog(
        context: context,
        builder: (_) => Dialog(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (url != null)
                Image.network(url),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    SizedBox(height: 8),
                    Text(description),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Close'),
              ),
            ],
          ),
        ),
      );
    },
    child: ClipRRect(
      // ... existing card code
    ),
  );
}
```

---

## 🔍 Troubleshooting

### Images not loading?
- ✅ Check Firebase Storage rules allow public read
- ✅ Verify image URLs are complete and valid
- ✅ Check internet connection on device
- ✅ Ensure images are under 10MB

### Grid looks empty?
- ✅ Verify Firestore collection name: `education_infographics`
- ✅ Check documents have `imageUrl` field
- ✅ Verify `order` field exists for sorting

### Images load slowly?
- ✅ Compress images before uploading (use TinyPNG)
- ✅ Use WebP format for better compression
- ✅ Keep images under 500KB if possible

---

## 📚 Resources

- **Free Infographic Templates**: https://www.canva.com/templates/infographics/
- **Recycling Icons**: https://www.flaticon.com/search?word=recycling
- **Environmental Stats**: https://www.epa.gov/recyclingstrategy
- **Firebase Storage Docs**: https://firebase.google.com/docs/storage

---

## ✅ Checklist

- [ ] Download or create 4-6 infographics
- [ ] Optimize image sizes (< 2MB each)
- [ ] Upload to Firebase Storage
- [ ] Copy download URLs
- [ ] Create `education_infographics` collection in Firestore
- [ ] Add documents with order, title, imageUrl fields
- [ ] Update Storage security rules
- [ ] Test in app
- [ ] Verify images load correctly
- [ ] (Optional) Add UiTM branding

---

**Need help?** Check the Firebase Console logs or use Flutter DevTools to debug network requests.
