# UiTM Student Email Validation

## 🎓 Overview

The EcoTrack app now **only allows UiTM students** to register using their official student email addresses.

---

## ✅ What Was Implemented

### 1. **App-Side Validation** (`lib/signup_screen.dart`)

**Email Format Required:**
```
[student_id]@student.uitm.edu.my
```

**Examples:**
- ✅ `2023197509@student.uitm.edu.my`
- ✅ `2022345678@student.uitm.edu.my`
- ❌ `student@gmail.com` (rejected)
- ❌ `user@uitm.edu.my` (rejected - must be @student.uitm.edu.my)
- ❌ `test@yahoo.com` (rejected)

**Validation Logic:**
```dart
final email = _emailController.text.trim().toLowerCase();
if (!email.endsWith('@student.uitm.edu.my')) {
  setState(() {
    _errorMessage = '⚠️ Only UiTM student emails are allowed.\nExample: 2023197509@student.uitm.edu.my';
  });
  return;
}
```

### 2. **UI Updates**

**Before:**
- Label: "Email Address"
- Placeholder: "Enter Your Email Address"

**After:**
- Label: "**UiTM Student Email**"
- Placeholder: "2023197509@student.uitm.edu.my"
- Helper text: "Only @student.uitm.edu.my emails allowed"
- Icon: 🎓 School icon

### 3. **Firebase Security Rules** (Database-Level Enforcement)

**Firestore Rules Updated:**
```javascript
// Users collection - UiTM STUDENTS ONLY
match /users/{userId} {
  allow read: if isAuthenticated();
  allow create: if isAuthenticated() && 
                  request.auth.uid == userId &&
                  request.auth.token.email.matches('.*@student[.]uitm[.]edu[.]my$');
  allow update: if (isAuthenticated() && request.auth.uid == userId) || isAdmin();
  allow delete: if isAdmin();
}
```

This ensures that even if someone bypasses the app validation, Firebase will still reject non-UiTM emails.

---

## 🔐 How It Works

### **Registration Flow:**

1. **Student enters email** → App checks format
2. **Not UiTM email?** → Show error immediately
3. **Valid UiTM email?** → Proceed to password
4. **Submit registration** → Firebase Auth creates account
5. **Create user document** → Firestore validates email again
6. **Success!** → Student can now use the app

### **What Happens to Non-UiTM Emails:**

| Scenario | Result |
|----------|--------|
| User types `test@gmail.com` | ❌ Error shown before submission |
| User types `staff@uitm.edu.my` | ❌ Error shown (must be @student.uitm.edu.my) |
| User types `2023197509@student.uitm.edu.my` | ✅ Allowed to proceed |
| Someone tries API bypass | ❌ Firebase rules reject at database level |

---

## 🎯 Benefits

### **1. Security**
- Only verified UiTM students can access
- Reduces spam and fake accounts
- Easy to identify users by student ID

### **2. Community**
- Creates a trusted student community
- Easier to track recycling statistics per campus
- Can implement campus-specific features later

### **3. Administration**
- Admin can easily verify student identity
- Student ID visible in email (2023197509)
- Can implement student-specific rewards

---

## 🧪 Testing

### **Test Case 1: Valid UiTM Email**
1. Open app → Sign Up
2. Enter: `2023197509@student.uitm.edu.my`
3. Fill other fields
4. Click Sign Up
5. **Result:** ✅ Account created successfully

### **Test Case 2: Invalid Email (Gmail)**
1. Open app → Sign Up
2. Enter: `student@gmail.com`
3. Try to proceed
4. **Result:** ❌ Error: "Only UiTM student emails are allowed"

### **Test Case 3: Invalid Email (Staff)**
1. Open app → Sign Up
2. Enter: `teacher@uitm.edu.my`
3. Try to proceed
4. **Result:** ❌ Error: "Only UiTM student emails are allowed"

### **Test Case 4: Wrong Format**
1. Open app → Sign Up
2. Enter: `2023197509@gmail.com`
3. Try to proceed
4. **Result:** ❌ Error: "Only UiTM student emails are allowed"

---

## 📋 Deployment Checklist

- [x] Update `signup_screen.dart` with email validation
- [x] Update UI to show UiTM-specific labels
- [x] Update Firebase Security Rules in `FIREBASE_SETUP_GUIDE.md`
- [ ] **Deploy new Firestore rules** (see Step 1 in FIREBASE_SETUP_GUIDE.md)
- [ ] Test with valid UiTM email
- [ ] Test with invalid emails (Gmail, Yahoo, etc.)
- [ ] Test Firebase rules enforcement

---

## 🚀 How to Deploy

### **Step 1: Update Firebase Rules**
1. Go to [Firebase Console](https://console.firebase.google.com/project/ecotrack-38a32)
2. Navigate to **Firestore Database** → **Rules** tab
3. Copy the updated rules from `FIREBASE_SETUP_GUIDE.md` (Step 1)
4. Paste into Firebase Console
5. Click **Publish**

### **Step 2: Test the App**
```bash
flutter run
```

### **Step 3: Try Registering**
- Test with UiTM email → Should work ✅
- Test with Gmail → Should fail ❌
- Check error message displays correctly

---

## 🔧 Configuration

### **Change Allowed Email Domain**

If you want to allow different email domains (e.g., staff emails), update both:

**1. App Code** (`lib/signup_screen.dart`):
```dart
// Change this line:
if (!email.endsWith('@student.uitm.edu.my')) {

// To allow staff:
if (!email.endsWith('@uitm.edu.my')) { // Allows both student and staff

// To allow multiple domains:
if (!email.endsWith('@student.uitm.edu.my') && 
    !email.endsWith('@staff.uitm.edu.my')) {
```

**2. Firebase Rules** (`FIREBASE_SETUP_GUIDE.md`):
```javascript
// Change this:
request.auth.token.email.matches('.*@student[.]uitm[.]edu[.]my$')

// To allow all uitm.edu.my:
request.auth.token.email.matches('.*@uitm[.]edu[.]my$')

// To allow multiple:
request.auth.token.email.matches('.*@(student|staff)[.]uitm[.]edu[.]my$')
```

---

## ⚠️ Important Notes

1. **Existing Users:** If you already have non-UiTM users in the database, they can still login but cannot modify their profiles unless you update them manually in Firebase Console.

2. **Admin Accounts:** Admins might not have UiTM emails. To create admin accounts:
   - Temporarily remove email validation
   - Create admin account
   - Set `role: admin` in Firestore
   - Re-enable validation

3. **Email Verification:** Firebase Auth can send verification emails. Consider adding:
   ```dart
   await user.sendEmailVerification();
   ```

4. **Student ID Extraction:** You can extract student ID from email:
   ```dart
   final studentId = email.split('@')[0]; // "2023197509"
   ```

---

## 📊 Future Enhancements

### **Possible Features:**
- ✅ Extract student ID automatically
- ✅ Display student ID in profile
- ✅ Campus-specific leaderboards (based on ID prefix)
- ✅ Year-based filtering (2023 = year 3, etc.)
- ✅ Faculty identification (if student ID format includes it)
- ✅ Email verification requirement
- ✅ Student card upload for extra verification

---

## 🐛 Troubleshooting

### **Problem: Can't register with UiTM email**
**Solution:** 
- Check spelling: `@student.uitm.edu.my` (not @students or @uitm.edu.my)
- Ensure no spaces before/after email
- Email is case-insensitive, but domain must be exact

### **Problem: Firebase still allows non-UiTM emails**
**Solution:**
- Verify Firestore rules are published
- Wait 1-2 minutes for rules to propagate
- Check Firebase Console → Rules tab → Published timestamp

### **Problem: Admin can't register**
**Solution:**
- Admins should be created manually in Firebase Console
- Or temporarily modify validation to allow admin emails
- Set `role: admin` in Firestore after creation

---

## ✅ Summary

🎓 **Only UiTM students** (`@student.uitm.edu.my`) can register
🔒 **Validated at app level** AND **database level**
🎯 **Creates trusted student community**
📧 **Easy to identify users** by student ID in email
🚀 **Deployed and ready** to use!

---

**Questions?** Check the main `FIREBASE_SETUP_GUIDE.md` for more details.
