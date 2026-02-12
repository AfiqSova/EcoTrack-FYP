# 🌍 EcoTrack: Smart Recycling Bin System

**A complete IoT solution for automated waste management with gamified recycling rewards**

---

## 🎯 Project Overview

EcoTrack is an end-to-end smart recycling system that combines:
- **Flutter mobile app** for QR scanning and user engagement
- **Firebase backend** for real-time data sync and authentication
- **ESP32 microcontroller** for automated bin lid control
- **IoT sensors** (HC-SR04 ultrasonic, SG90 servo) for proximity detection

### Key Features
✅ QR code bin identification  
✅ Automatic lid opening via Firebase trigger  
✅ Proximity-based auto-close (HC-SR04 sensor)  
✅ Points-based reward system (+10 points per disposal)  
✅ Real-time disposal tracking  
✅ Manual BLE control interface (optional testing)  

---

## 📦 What's Implemented

### ✅ Complete Flutter App
- **User authentication** (Firebase Auth)
- **QR code scanner** (Mobile Scanner)
- **Points management** system with history
- **Firebase integration** for lid commands
- **BLE connection screen** for manual ESP32 control
- **Real-time disposal recording**

### ✅ Firebase Backend
- **Firestore collections**: users, bins, disposals
- **Realtime Database**: bin lid commands
- **Points system**: automatic awarding and tracking
- **Secure authentication** with email/password

### ✅ ESP32 Firmware
- **WiFi connectivity** for cloud integration
- **Firebase polling** (500ms interval)
- **Servo control** (SG90 motor: 90° closed, 180° open)
- **Ultrasonic sensor** (HC-SR04 proximity detection)
- **Auto-close logic** (3 seconds after user leaves)
- **Status updates** back to Firebase

---

## 🚀 Quick Start

### 1. Flutter App Setup
```bash
cd ecotrack_warp
flutter pub get
flutter run -d <device>
```

**Note**: BLE features require a **physical Android device** (emulator doesn't support Bluetooth).

### 2. Firebase Configuration
See **[SETUP_CHECKLIST.md](SETUP_CHECKLIST.md)** for:
- Enabling Realtime Database
- Creating bin documents
- Setting security rules
- Getting database secrets

### 3. ESP32 Hardware Setup
See **[ESP32_Arduino_Sketch.ino](ESP32_Arduino_Sketch.ino)** for:
- Wiring diagram (GPIO 4, 5, 18)
- Library installation (Firebase ESP32)
- Configuration (WiFi, Firebase credentials)
- Upload instructions

---

## 📚 Documentation Files

| File | Purpose |
|------|---------|
| **[ECOTRACK_INTEGRATION_GUIDE.md](ECOTRACK_INTEGRATION_GUIDE.md)** | Comprehensive setup and flow documentation |
| **[SETUP_CHECKLIST.md](SETUP_CHECKLIST.md)** | Step-by-step checklist for deployment |
| **[ARCHITECTURE_DIAGRAM.md](ARCHITECTURE_DIAGRAM.md)** | Visual system architecture and data flow |
| **[ESP32_Arduino_Sketch.ino](ESP32_Arduino_Sketch.ino)** | Production-ready ESP32 firmware |

---

## 🔄 User Flow

```
1. User opens EcoTrack app
2. Taps "Scan & Recycle" → Scans bin QR code
3. Selects waste type (plastic/paper/metal/etc.)
4. App sends OPEN command to Firebase
5. ESP32 detects command → Opens servo lid (180°)
6. User disposes waste in bin
7. HC-SR04 sensor detects user presence
8. User leaves (distance > 15cm for 3 sec)
9. ESP32 auto-closes lid (90°)
10. App shows "+10 Points Earned! ✅"
11. Points added to user account
```

---

## 🛠️ Tech Stack

### Frontend
- **Flutter** 3.9+ (Dart SDK)
- **Firebase Auth** for authentication
- **Cloud Firestore** for data storage
- **Mobile Scanner** for QR codes
- **Flutter Reactive BLE** for ESP32 manual control

### Backend
- **Firebase Realtime Database** (ESP32 commands)
- **Cloud Firestore** (user data, disposals)
- **Firebase Authentication** (email/password)

### Hardware
- **ESP32 DOIT** (WiFi + Bluetooth)
- **SG90 Servo Motor** (bin lid control)
- **HC-SR04 Ultrasonic Sensor** (proximity detection)
- **Breadboard + jumper wires**

### Firmware
- **Arduino IDE** 2.0+
- **Firebase Arduino Library** by Mobizt
- **Servo Library** (built-in)

---

## 📊 Firebase Schema

### Firestore Collections
```
/bins/{binId}
  - location: string
  - type: string
  - active: boolean

/disposals/{disposalId}
  - userId: string
  - binId: string
  - itemType: string
  - timestamp: Timestamp
  - status: "pending" | "completed"

/users/{userId}
  - email: string
  - points: number
  - idNumber: number
  /pointHistory/{historyId}
    - points: number
    - reason: string
    - timestamp: Timestamp
```

### Realtime Database
```
/bins/{binId}
  - lidCommand: "OPEN" | ""
  - lidCommandTime: number
  - status: "open" | "closed"
```

---

## 🔐 Security Notes

### Production Deployment:
1. Update Firebase Realtime DB rules to require authentication
2. Enable App Check for Flutter app
3. Rotate Firebase database secrets regularly
4. Implement rate limiting on bin commands
5. Add SSL certificate pinning for ESP32

---

## 🐛 Troubleshooting

| Issue | Solution |
|-------|----------|
| ESP32 can't connect to WiFi | Verify 2.4GHz network, check SSID/password |
| Servo doesn't move | Confirm 5V power supply, check GPIO 4 connection |
| Firebase command not received | Check database rules, verify database secret |
| BLE scan finds no devices | Use physical Android device (not emulator) |
| Points not awarded | Ensure user is logged in, check Firestore permissions |

See **[ECOTRACK_INTEGRATION_GUIDE.md](ECOTRACK_INTEGRATION_GUIDE.md)** for detailed troubleshooting.

---

## 📝 Testing Checklist

- [ ] ESP32 connects to WiFi successfully
- [ ] ESP32 polls Firebase every 500ms
- [ ] Servo opens when "OPEN" command received
- [ ] HC-SR04 detects user proximity (<15cm)
- [ ] Servo auto-closes after user leaves
- [ ] Flutter app scans QR codes
- [ ] Firebase receives disposal records
- [ ] Points are awarded correctly
- [ ] User can see updated point balance

---

## 🎓 Learning Resources

- [Firebase Flutter Setup](https://firebase.flutter.dev/)
- [ESP32 Getting Started](https://docs.espressif.com/projects/esp-idf/en/latest/esp32/)
- [HC-SR04 Tutorial](https://randomnerdtutorials.com/complete-guide-for-ultrasonic-sensor-hc-sr04/)
- [SG90 Servo Guide](https://www.micropik.com/PDF/SG90Servo.pdf)
- [Flutter BLE Package](https://pub.dev/packages/flutter_reactive_ble)

---

## 🤝 Contributing

This is a complete smart recycling system ready for deployment. Future enhancements:
- Multi-compartment bins (separate servo per type)
- Weight sensors for accurate tracking
- Solar-powered ESP32 setup
- Waste level monitoring with IR sensors
- Leaderboards and social features
- Admin dashboard for bin fleet management

---

## 📄 License

This project is educational and demonstration-ready. Adapt for your needs!

---

## 👨‍💻 Project Structure

```
ecotrack_warp/
├── lib/
│   ├── main.dart                      # App entry point
│   ├── main_navigation.dart           # Bottom nav bar
│   ├── scan_qr_screen.dart           # QR scanner + Firebase trigger
│   ├── arduino_connect_screen.dart   # Manual BLE control
│   ├── arduino_service.dart          # BLE service layer
│   ├── user_service.dart             # Points management
│   ├── auth_service.dart             # Firebase auth
│   └── ...
├── android/
│   └── app/src/main/AndroidManifest.xml  # BLE permissions
├── ESP32_Arduino_Sketch.ino          # ESP32 firmware
├── ECOTRACK_INTEGRATION_GUIDE.md     # Full documentation
├── SETUP_CHECKLIST.md                # Deployment checklist
├── ARCHITECTURE_DIAGRAM.md           # System diagrams
└── README_ECOTRACK.md                # This file
```

---

**Built with 💚 for a sustainable future**

🌍 **Reduce. Reuse. Recycle. Reward.** ♻️
