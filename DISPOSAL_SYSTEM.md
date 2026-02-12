# 🎯 EcoTrack Disposal Detection & Points System

## Overview
Automatic point awarding system that listens to ESP32 disposal confirmations and awards points to users in real-time.

## How It Works

### 1. **User Scans QR Code** 
- User scans bin QR code (e.g., `bin_002`)
- App starts a disposal session: `DisposalService().startScanSession(binId, userId)`
- Session is active for 2 minutes

### 2. **User Disposes Item**
- User places hand near bin → HC-SR04 sensor detects
- ESP32 opens lid automatically
- User disposes item
- Lid closes after 3 seconds

### 3. **ESP32 Confirms Disposal**
- ESP32 writes to Firebase Realtime Database:
  ```
  disposal_logs/{randomKey}
  {
    "binId": "bin_002",
    "timestamp": "12345678",
    "type": "auto_detected",
    "status": "confirmed"
  }
  ```

### 4. **App Awards Points Automatically**
- `DisposalService` listens to `disposal_logs`
- When new disposal detected:
  - Checks if there's an active session for that bin
  - Awards points to the user who scanned the QR
  - Base: **10 points**
  - Bonus: +5 for Metal, +3 for Plastic, +2 for Paper
- Points update in real-time on Home Screen

## Files Modified

### ✅ New Files
- **`lib/disposal_service.dart`** - Core disposal monitoring service

### ✅ Updated Files
- **`lib/main.dart`** - Starts disposal service on app launch
- **`lib/scan_qr_screen.dart`** - Starts session when QR scanned
- **`lib/bin_locator_screen.dart`** - Shows real-time bin status (online/offline)
- **`lib/home_screen.dart`** - Already shows real-time points with StreamBuilder

## Key Features

### 🔥 Real-time Bin Status
```dart
// Check if ESP32 is online
Stream<bool> isOnline = DisposalService().getBinStatus(binId)
  .map((status) => status['isOnline']);
```

### 💰 Automatic Points
- No manual confirmation needed
- Anti-cheat detection built-in:
  - Max 3 disposals per minute
  - 10-second cooldown between disposals
  - Logs suspicious activity to Firebase

### 📊 Real-time Updates
- Home screen points update instantly
- Bin status updates every 500ms
- No page refresh needed

## Firebase Structure

### Realtime Database
```
bins/
  bin_002/
    status: "ready" | "open" | "closed"
    distance: 12.5
    isOpen: false
    lastUpdate: timestamp

disposal_logs/
  {randomKey}/
    binId: "bin_002"
    timestamp: "12345678"
    type: "auto_detected"
    status: "confirmed"

suspicious_activity/
  {randomKey}/
    type: "rapid_disposals"
    binId: "bin_002"
    timestamp: "12345678"
    description: "More than 3 disposals in 1 minute"
```

### Firestore
```
disposals/
  {docId}/
    userId: "abc123"
    binId: "bin_002"
    timestamp: serverTimestamp
    source: "esp32_sensor"

users/
  {userId}/
    pointsMonthly: 150
    pointsTotal: 850
```

## Testing

1. **Test with ESP32:**
   - Upload ESP32 code to device
   - Connect to WiFi hotspot
   - Scan QR code in app
   - Place hand near sensor
   - Wait for lid to close
   - Check points increase!

2. **Test without ESP32 (Manual):**
   - Go to Firebase Realtime Database
   - Write to `disposal_logs`:
     ```json
     {
       "binId": "bin_002",
       "timestamp": "123456",
       "type": "auto_detected",
       "status": "confirmed"
     }
     ```
   - Points should be awarded if session is active

3. **Check Logs:**
   - Open Android Studio console
   - Look for:
     - `✅ Disposal monitoring service started`
     - `📱 DisposalService: Started session for bin_002`
     - `🔥 DisposalService: New disposal detected!`
     - `🎉 Points awarded successfully!`

## Troubleshooting

### Points not awarded?
1. Check if disposal service started: Look for `✅ Disposal monitoring service started` in logs
2. Check if session is active: Scan QR again (sessions expire after 2 min)
3. Check Firebase Realtime Database URL in main.dart
4. Verify ESP32 is writing to `disposal_logs` (not just `status`)

### ESP32 showing offline?
1. Check WiFi connection on ESP32
2. Verify Firebase Realtime Database URL matches
3. Check if ESP32 is updating `status/lastUpdate` field

### Bin status not updating?
1. Verify bin ID matches (case-sensitive!)
2. Check Firebase Realtime Database security rules
3. Ensure ESP32 is writing to correct path: `bins/{binId}/status`

## Security Notes

⚠️ **Current Implementation:**
- No authentication on ESP32 writes
- Anyone with Firebase URL can write to database
- Vulnerable to fake disposal submissions

🔒 **Recommended Improvements:**
1. Add Firebase Authentication to ESP32
2. Implement Firestore Security Rules
3. Add server-side validation (Cloud Functions)
4. Verify user location matches bin location
5. Add QR code encryption with timestamp

## Next Steps

1. ✅ Disposal detection - DONE
2. ✅ Real-time points - DONE  
3. ✅ Bin status monitoring - DONE
4. ⏳ Anti-cheat refinement
5. ⏳ Admin dashboard for suspicious activity
6. ⏳ Push notifications for points earned
7. ⏳ Server-side validation
