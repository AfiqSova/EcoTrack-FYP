# 🚀 EcoTrack Quick Start Checklist

## ✅ Flutter App Setup

- [x] ✓ BLE library added (`flutter_reactive_ble: ^5.4.0`)
- [x] ✓ Android BLE permissions configured
- [x] ✓ Points system implemented (`UserService.addPoints()`)
- [x] ✓ QR scan triggers Firebase command
- [x] ✓ Disposal records created in Firestore
- [x] ✓ Arduino connection screen with manual controls
- [ ] Run `flutter pub get` (if not already done)
- [ ] Test on physical Android device (BLE requires hardware)

## 📱 Firebase Configuration

### Realtime Database Setup:
- [ ] Go to Firebase Console → Realtime Database
- [ ] Click "Create Database"
- [ ] Choose location (e.g., US-central)
- [ ] Start in **Test Mode** (for development)
- [ ] Update rules to:
```json
{
  "rules": {
    "bins": {
      "$binId": {
        ".read": true,
        ".write": true
      }
    }
  }
}
```

### Create Initial Bin Data:
- [ ] In Realtime Database, create:
```
bins/
  bin_001/
    location: "Test Location"
    type: "general"
    lidCommand: ""
    status: "closed"
```

### Firestore Collections:
- [ ] Verify `bins` collection exists
- [ ] Add sample bin document:
```json
{
  "id": "bin_001",
  "location": "Parking Lot A",
  "type": "general",
  "active": true
}
```

### Get Database Secret:
- [ ] Firebase Console → Project Settings
- [ ] Service Accounts tab
- [ ] Database Secrets section
- [ ] Copy secret key for ESP32 Arduino sketch

## 🎛️ ESP32 Hardware Setup

### Required Components:
- [ ] ESP32 DOIT WiFi Bluetooth Type-C board
- [ ] SG90 Micro Servo motor
- [ ] HC-SR04 Ultrasonic sensor
- [ ] Breadboard
- [ ] Jumper wires (male-to-male)
- [ ] USB Type-C cable for programming

### Wiring Checklist:
- [ ] **Servo SG90**:
  - [ ] Red wire → Breadboard 5V rail
  - [ ] Brown wire → Breadboard GND rail
  - [ ] Signal (orange/yellow) → ESP32 GPIO 4
  
- [ ] **HC-SR04 Sensor**:
  - [ ] VCC → Breadboard 5V rail
  - [ ] GND → Breadboard GND rail
  - [ ] TRIG → ESP32 GPIO 5
  - [ ] ECHO → ESP32 GPIO 18
  
- [ ] **Power**:
  - [ ] ESP32 5V → Breadboard 5V rail
  - [ ] ESP32 GND → Breadboard GND rail

## 💻 Arduino IDE Setup

### Install Software:
- [ ] Download Arduino IDE (v2.0+) from arduino.cc
- [ ] Install ESP32 board support:
  - [ ] File → Preferences
  - [ ] Add URL: `https://dl.espressif.com/dl/package_esp32_index.json`
  - [ ] Tools → Board → Boards Manager
  - [ ] Search "ESP32" → Install by Espressif

### Install Libraries:
- [ ] Sketch → Include Library → Manage Libraries
- [ ] Search and install:
  - [ ] `Firebase Arduino Client Library by Mobizt` (v4.x)
  - [ ] `Servo` (built-in, verify installed)

### Configure Sketch:
- [ ] Open `ESP32_Arduino_Sketch.ino` from project root
- [ ] Edit configuration section (lines 33-37):
  ```cpp
  #define SSID "YOUR_SSID"           // ← Your WiFi name
  #define PASSWORD "YOUR_PASSWORD"   // ← Your WiFi password
  #define FIREBASE_HOST "yourproject.firebaseio.com"  // ← From Firebase
  #define FIREBASE_AUTH "YOUR_DATABASE_SECRET"        // ← From Firebase
  #define BIN_ID "bin_001"           // ← Match Firestore bin ID
  ```

### Upload to ESP32:
- [ ] Tools → Board → ESP32 Dev Module (or DOIT ESP32 DEVKIT V1)
- [ ] Tools → Port → Select COM port (e.g., COM3, /dev/ttyUSB0)
- [ ] Click Upload button (→)
- [ ] Wait for "Hard resetting via RTS pin..." message
- [ ] Open Serial Monitor (Tools → Serial Monitor)
- [ ] Set baud rate to **115200**
- [ ] Verify startup messages appear

## 🔬 Testing Phase

### ESP32 Verification:
- [ ] Serial Monitor shows WiFi connected
- [ ] Serial Monitor shows Firebase initialized
- [ ] Manually change `bins/bin_001/lidCommand` to "OPEN" in Firebase console
- [ ] Verify servo moves to open position (180°)
- [ ] Wave hand near HC-SR04 sensor
- [ ] Verify distance readings in Serial Monitor
- [ ] Wait 3 seconds after removing hand
- [ ] Verify servo auto-closes (90°)

### Flutter App Testing:
- [ ] Build and run app on **physical Android device**
- [ ] Log in as test user
- [ ] Navigate to "Scan & Recycle" tab
- [ ] Generate QR code for `bin_001` (use online QR generator)
- [ ] Scan QR code with app
- [ ] Select waste type (e.g., "plastic")
- [ ] Verify dialog shows "+10 Points Earned"
- [ ] Check Firebase → Realtime DB → `bins/bin_001/lidCommand` = "OPEN"
- [ ] Watch ESP32 servo open automatically

### End-to-End Flow:
- [ ] User scans QR → App sends command
- [ ] ESP32 receives command → Servo opens
- [ ] User disposes waste → Sensor detects presence
- [ ] User leaves → Sensor detects absence
- [ ] Servo auto-closes after 3 seconds
- [ ] Firebase status updates
- [ ] Points awarded to user account

## 📊 Monitoring & Debugging

### Firebase Console:
- [ ] Monitor Realtime Database for live updates
- [ ] Check Firestore `disposals` collection for new entries
- [ ] Verify `users/{uid}/points` increments correctly

### ESP32 Serial Monitor:
- [ ] Watch for WiFi connection messages
- [ ] Check Firebase polling logs
- [ ] Monitor distance sensor readings
- [ ] Verify servo actuation logs

### Flutter Debug Console:
- [ ] Check for Firebase connection errors
- [ ] Verify disposal records created
- [ ] Validate points awarded successfully

## 🎯 Production Deployment

### Security:
- [ ] Update Firebase Realtime Database rules (restrict to authenticated users)
- [ ] Update Firestore security rules
- [ ] Enable App Check for Flutter app
- [ ] Rotate Firebase database secrets

### Optimization:
- [ ] Reduce ESP32 polling interval if needed (currently 500ms)
- [ ] Add error recovery logic
- [ ] Implement watchdog timer for ESP32
- [ ] Add offline queue for disposals

### User Experience:
- [ ] Create bin QR code stickers
- [ ] Print setup instructions for bins
- [ ] Add notification when points awarded
- [ ] Implement disposal history view

## 🆘 Common Issues

| Problem | Solution |
|---------|----------|
| ESP32 can't connect to WiFi | Check SSID/PASSWORD, verify 2.4GHz network |
| Servo doesn't move | Check 5V power, verify GPIO 4 connection |
| Firebase command not received | Verify Realtime DB rules, check database secret |
| Points not awarded | Check user logged in, verify Firestore write permissions |
| BLE scan shows no devices | Use physical Android device (not emulator) |
| HC-SR04 shows 0cm | Check TRIG/ECHO wiring, add 330Ω resistor on ECHO |

## 📚 Reference Files

- **Integration Guide**: `ECOTRACK_INTEGRATION_GUIDE.md` (detailed documentation)
- **ESP32 Code**: `ESP32_Arduino_Sketch.ino` (ready to upload)
- **Flutter Services**: 
  - `lib/user_service.dart` (points management)
  - `lib/arduino_service.dart` (BLE communication)
  - `lib/scan_qr_screen.dart` (QR scan + Firebase trigger)
  - `lib/arduino_connect_screen.dart` (manual control UI)

## ✨ Ready to Go!

Once all checkboxes are ticked, your smart recycling bin system is fully operational! 🎉

**Scan QR → Bin Opens → User Recycles → Lid Closes → Points Earned** 🌍♻️
