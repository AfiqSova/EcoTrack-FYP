# 🔄 EcoTrack New Flow (Single Sensor)

## ✅ **Your Requested Flow**

```
1. User scans QR code in app
   ↓
2. User waves hand at HC-SR04 sensor
   ↓
3. Lid opens automatically
   ↓
4. User throws waste in bin
   ↓
5. User removes hand → Lid auto-closes after 3 seconds
   ↓
6. ESP32 confirms disposal to Firebase
   ↓
7. App detects confirmation
   ↓
8. User receives +10 points
   ↓
9. App shows success popup
```

---

## 📱 **App Flow (Updated)**

### Step 1: QR Scan
```dart
User opens app → Taps "Scan QR" → Scans bin QR code
```

**What happens:**
- App validates bin exists in Firestore
- Shows waste type selection (Recyclable/Non-recyclable)
- **Does NOT send OPEN command** (sensor will trigger)

### Step 2: Waiting Dialog
```
App shows progress dialog:
┌───────────────────────────────────┐
│  Recycling in Progress            │
├───────────────────────────────────┤
│ ✅ 1. QR Code Scanned             │
│ ⏳ 2. Wave Hand at Sensor         │
│ ⏳ 3. Throw Waste in Bin          │
│ ⏳ 4. Detecting Disposal...       │
└───────────────────────────────────┘
```

### Step 3: Listening for Status
```dart
App listens to: /bins/bin_001/status

Statuses:
- "ready" → Waiting for hand wave
- "open" → Lid is open, throw waste
- "closed" → Lid closed, detecting disposal
- "disposal_confirmed" → Success! Award points
```

---

## 🤖 **ESP32 Flow (Updated - Single Sensor)**

### Hardware Setup
```
HC-SR04 Sensor → GPIO 25 (TRIG), GPIO 26 (ECHO)
SG90 Servo     → GPIO 27
WiFi           → UiTM WiFi STUDENT
```

### Behavior

#### 1. Idle State
```
Sensor constantly measures distance
Lid is CLOSED (servo at 0°)
Status: "ready"
```

#### 2. Hand Detection
```
Distance < 15cm detected
  ↓
Serial: ">>> SENSOR TRIGGER: Hand detected at Xcm"
  ↓
Servo rotates to 90° (LID OPENS)
  ↓
Update Firebase status: "open"
```

#### 3. Lid Open
```
While lid is open:
- Keep measuring distance
- If hand still near (< 15cm): Keep lid open, reset timer
- If hand removed (> 15cm): Start 3-second countdown
```

#### 4. Auto-Close
```
No object detected for 3 seconds
  ↓
Serial: ">>> AUTO-CLOSE: No object for 3 seconds"
  ↓
Servo rotates to 0° (LID CLOSES)
  ↓
Update Firebase status: "closed"
  ↓
Serial: "✅ DISPOSAL CONFIRMED"
  ↓
Update Firebase status: "disposal_confirmed"
```

#### 5. Reset
```
After 1 second delay:
Status: "ready"
Ready for next disposal
```

---

## 🔥 **Firebase Structure**

### Realtime Database
```json
{
  "bins": {
    "bin_001": {
      "lidCommand": "",      // Not used in new flow
      "status": "ready"      // ready|open|closed|disposal_confirmed
    }
  }
}
```

### Firestore
```
bins/
  bin_001/
    location: "Campus Main Entrance"
    type: "recyclable"
    status: "active"

disposals/
  {docId}/
    userId: "user123"
    binId: "bin_001"
    itemType: "recyclable"
    timestamp: 2025-11-05 10:30:00
    status: "completed"

users/
  {uid}/
    points: 110
    pointHistory/
      {docId}/
        points: 10
        reason: "Disposal at bin_001"
        timestamp: 2025-11-05 10:30:00
```

---

## 📊 **Complete Sequence Diagram**

```
USER                    FLUTTER APP              FIREBASE              ESP32
  │                          │                       │                    │
  │──── Scan QR ────────────→│                       │                    │
  │                          │──── Validate Bin ───→│                    │
  │                          │←──── Bin Data ───────│                    │
  │←─ Select Waste Type ────│                       │                    │
  │──── Recyclable ─────────→│                       │                    │
  │                          │──── Listen Status ───→│                    │
  │                          │                       │                    │
  │                                                   │                    │
  │──── Wave Hand ──────────────────────────────────────────────────────→│
  │                                                   │←─ open ───────────│
  │                          │←─ status: "open" ─────│                    │
  │                          │  (Update UI)          │                    │
  │                                                   │                    │
  │──── Throw Waste ────────────────────────────────────────────────────→│
  │──── Remove Hand ────────────────────────────────────────────────────→│
  │                                                   │                    │
  │                          │                       │ (3 sec delay)      │
  │                                                   │←─ closed ──────────│
  │                          │←─ status: "closed" ───│                    │
  │                          │  (Update UI)          │                    │
  │                                                   │                    │
  │                                                   │←─ disposal_conf ───│
  │                          │←─ status: "conf" ─────│                    │
  │                          │──── Record Disposal ─→│                    │
  │                          │──── Award Points ────→│                    │
  │                          │←──── Total Points ────│                    │
  │←─ Success Popup ────────│                       │                    │
  │   +10 Points! 🎉        │                       │                    │
  │                          │                       │                    │
```

---

## 🧪 **Testing Steps**

### 1. Upload ESP32 Code
```
Arduino IDE:
1. Open ESP32_Hybrid_Sketch.ino
2. Verify WiFi credentials are set
3. Upload to ESP32
4. Open Serial Monitor (115200 baud)
```

Expected output:
```
========== ECOTRACK SMART BIN ==========
Mode: HYBRID (Sensor + Firebase)
✓ HC-SR04 initialized (GPIO 25/26)
✓ Servo initialized (GPIO 27)
Connecting to WiFi: UiTM WiFi STUDENT...✓
IP Address: 192.168.x.x
========== SYSTEM READY ==========

Distance: 30 cm | Lid: CLOSED
```

### 2. Run Flutter App
```
flutter run -d R5CRB07GBWW
```

### 3. Test Flow
1. **Scan QR code** with text `bin_001`
2. **Select waste type** (Recyclable)
3. **Watch app** - should show waiting dialog
4. **Wave hand** near HC-SR04 sensor
5. **ESP32 Serial** should show:
   ```
   >>> SENSOR TRIGGER: Hand detected at 12cm
   🔓 OPENING LID
   ```
6. **App updates** to "Lid is OPEN - dispose now!"
7. **Throw waste** in bin
8. **Remove hand** and wait 3 seconds
9. **ESP32 Serial** should show:
   ```
   >>> AUTO-CLOSE: No object for 3 seconds
   🔒 CLOSING LID
   ✅ DISPOSAL CONFIRMED
   ```
10. **App shows** success popup: "Complete! +10 Points 🎉"

---

## ⚠️ **Important Notes**

### Single Sensor Limitation
- ✅ Opens lid when hand detected
- ✅ Keeps lid open while hand is near
- ✅ Auto-closes after hand removed
- ⚠️ Cannot distinguish between "hand waving" and "waste inside"
- ⚠️ Assumes disposal happened if lid was opened

### Why This Works
- User workflow requires them to approach bin
- Hand wave opens lid naturally
- Lid stays open for disposal
- Auto-close confirms action completed
- Simple and reliable

### Alternative (2 Sensors)
If you want to detect actual waste disposal:
- Sensor 1 (outside): Hand detection → Opens lid
- Sensor 2 (inside): Waste detection → Confirms disposal
- More accurate but requires 2 sensors

---

## 🎯 **Key Advantages**

✅ **Simple** - Only 1 sensor needed  
✅ **Reliable** - Direct sensor trigger  
✅ **Fast** - No app → ESP32 command delay  
✅ **Intuitive** - Natural hand wave gesture  
✅ **Failsafe** - Sensor works even without app  
✅ **Points system** - Gamification still works  

---

## 🔧 **Troubleshooting**

### Lid doesn't open when waving hand
- Check sensor wiring (GPIO 25/26)
- Verify Serial Monitor shows distance readings
- Try waving closer (< 15cm)

### App doesn't detect disposal
- Check Firebase Realtime Database rules
- Verify ESP32 has WiFi connection
- Check Firebase URL format in ESP32 code

### Points not awarded
- Verify Firestore rules allow writes
- Check user is authenticated
- Look for errors in app console

### Status gets stuck
- ESP32 resets status to "ready" after 1 second
- If stuck, manually reset in Firebase Console
- Check Serial Monitor for errors

---

## 🚀 **You're Ready!**

Your new flow is implemented and ready to test:
1. ✅ ESP32 code updated (single sensor)
2. ✅ Flutter app updated (listens for confirmation)
3. ✅ Disposal records created after confirmation
4. ✅ Points awarded only after successful disposal

**Upload the ESP32 code and test the flow!** 🎉
