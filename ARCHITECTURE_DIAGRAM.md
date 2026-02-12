# EcoTrack System Architecture

## System Components Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                         ECOTRACK ECOSYSTEM                          │
└─────────────────────────────────────────────────────────────────────┘

┌──────────────────┐         ┌──────────────────┐         ┌──────────────────┐
│   FLUTTER APP    │◄────────┤   FIREBASE       │────────►│   ESP32 BIN      │
│  (Mobile/Web)    │         │  (Cloud Backend) │         │   (Hardware)     │
└──────────────────┘         └──────────────────┘         └──────────────────┘
        │                             │                             │
        │                             │                             │
   ┌────▼────┐                  ┌─────▼─────┐               ┌──────▼──────┐
   │ User    │                  │ Firestore │               │ SG90 Servo  │
   │ Login   │                  │ Database  │               │ (Lid)       │
   └─────────┘                  └───────────┘               └─────────────┘
        │                             │                             │
   ┌────▼────┐                  ┌─────▼─────┐               ┌──────▼──────┐
   │ QR Scan │                  │ Realtime  │               │ HC-SR04     │
   │ Camera  │                  │ Database  │               │ (Distance)  │
   └─────────┘                  └───────────┘               └─────────────┘
        │                             │                             
   ┌────▼────┐                  ┌─────▼─────┐               
   │ Points  │                  │ Auth      │               
   │ Display │                  │ System    │               
   └─────────┘                  └───────────┘               
```

## Data Flow Architecture

```
┌───────────────────────────────────────────────────────────────────────┐
│                           USER INTERACTION                            │
└───────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │  1. Open EcoTrack App    │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │  2. Tap "Scan & Recycle" │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │  3. Scan Bin QR Code     │
                    │     (bin_001)            │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │  4. Select Waste Type    │
                    │     - Plastic            │
                    │     - Paper              │
                    │     - Metal, etc.        │
                    └──────────────────────────┘
                                   │
┌──────────────────────────────────┼──────────────────────────────────┐
│                    FIREBASE WRITES (3 operations)                    │
├──────────────────────────────────┼──────────────────────────────────┤
│                                  ▼                                   │
│   ┌────────────────────────────────────────────────────┐            │
│   │ A. Create Disposal Record in Firestore            │            │
│   │    Collection: disposals                           │            │
│   │    {                                               │            │
│   │      userId: "user_123",                           │            │
│   │      binId: "bin_001",                             │            │
│   │      itemType: "plastic",                          │            │
│   │      timestamp: 1729878234,                        │            │
│   │      status: "pending"                             │            │
│   │    }                                               │            │
│   └────────────────────────────────────────────────────┘            │
│                                  │                                   │
│                                  ▼                                   │
│   ┌────────────────────────────────────────────────────┐            │
│   │ B. Send OPEN Command to Realtime DB               │            │
│   │    Path: bins/bin_001/lidCommand                  │            │
│   │    Value: "OPEN"                                   │            │
│   └────────────────────────────────────────────────────┘            │
│                                  │                                   │
│                                  ▼                                   │
│   ┌────────────────────────────────────────────────────┐            │
│   │ C. Award Points to User                            │            │
│   │    Path: users/user_123/points                     │            │
│   │    Increment: +10                                  │            │
│   │    Create history entry in pointHistory subcoll.   │            │
│   └────────────────────────────────────────────────────┘            │
└──────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
┌──────────────────────────────────────────────────────────────────────┐
│                         ESP32 MONITORING                             │
└──────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ ESP32 Polls Firebase     │
                    │ Every 500ms              │
                    │ checkFirebaseCommand()   │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ Detects "OPEN" Command   │
                    │ Executes: openLid()      │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ Servo Motor Actuates     │
                    │ GPIO 4 → PWM Signal      │
                    │ Angle: 90° → 180°        │
                    └──────────────────────────┘
                                   │
                                   ▼
┌──────────────────────────────────────────────────────────────────────┐
│                       USER DISPOSES WASTE                            │
└──────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ HC-SR04 Sensor Active    │
                    │ Reads Distance (cm)      │
                    │ TRIG: GPIO 5             │
                    │ ECHO: GPIO 18            │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ User Near Bin:           │
                    │ Distance < 15cm          │
                    │ Reset timer              │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ User Leaves Bin:         │
                    │ Distance > 15cm          │
                    │ Start 3-second timer     │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ Auto-Close Triggered     │
                    │ closeLid()               │
                    │ Servo: 180° → 90°        │
                    └──────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ Update Firebase Status   │
                    │ bins/bin_001/status      │
                    │ Value: "closed"          │
                    └──────────────────────────┘
                                   │
                                   ▼
┌──────────────────────────────────────────────────────────────────────┐
│                         USER FEEDBACK                                │
└──────────────────────────────────────────────────────────────────────┘
                                   │
                                   ▼
                    ┌──────────────────────────┐
                    │ Flutter App Dialog       │
                    │ "✅ Recycling Complete"  │
                    │ "+10 Points Earned"      │
                    │ "Total: XXX points"      │
                    └──────────────────────────┘
```

## Hardware Connection Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                     ESP32 DOIT DEVKIT V1                        │
├─────────────────────────────────────────────────────────────────┤
│                                                                 │
│   [USB-C]                                                       │
│                                                                 │
│   5V ──────────────────────────┬──────────┐                    │
│   GND ─────────────────────────┼──────┐   │                    │
│                                │      │   │                    │
│   GPIO 4  ──────────────────────────────────────┐              │
│   GPIO 5  ──────────────────────────┐  │   │   │              │
│   GPIO 18 ────────────────────┐     │  │   │   │              │
│                                │     │  │   │   │              │
└────────────────────────────────┼─────┼──┼───┼───┼──────────────┘
                                 │     │  │   │   │
                                 │     │  │   │   │
                    ┌────────────┼─────┼──┘   │   │
                    │            │     │      │   │
                    │   ┌────────┼─────┘      │   │
                    │   │        │            │   │
                    ▼   ▼        ▼            ▼   ▼
         ┌──────────────────┐       ┌──────────────────┐
         │   HC-SR04        │       │   SG90 Servo     │
         │   Ultrasonic     │       │   Motor          │
         ├──────────────────┤       ├──────────────────┤
         │  VCC ───── 5V    │       │ Red ───── 5V     │
         │  TRIG ── GPIO 5  │       │ Brown ─── GND    │
         │  ECHO ── GPIO 18 │       │ Signal ── GPIO 4 │
         │  GND ───── GND   │       └──────────────────┘
         └──────────────────┘

                    ┌────────────────────┐
                    │   Breadboard       │
                    ├────────────────────┤
                    │  (+) 5V Rail       │
                    │  (-) GND Rail      │
                    └────────────────────┘
```

## Firebase Database Schema

```
Firebase Project
├── Realtime Database
│   └── bins/
│       └── bin_001/
│           ├── location: "Parking Lot A"
│           ├── type: "general"
│           ├── lidCommand: "OPEN" or ""
│           ├── lidCommandTime: 1729878234
│           └── status: "open" or "closed"
│
└── Firestore
    ├── bins/
    │   └── bin_001/
    │       ├── id: "bin_001"
    │       ├── location: "Parking Lot A"
    │       ├── type: "general"
    │       └── active: true
    │
    ├── disposals/
    │   └── {auto-generated-id}/
    │       ├── userId: "user_123"
    │       ├── binId: "bin_001"
    │       ├── binLocation: "Parking Lot A"
    │       ├── binType: "general"
    │       ├── itemType: "plastic"
    │       ├── timestamp: Timestamp
    │       └── status: "pending" → "completed"
    │
    └── users/
        └── {user-uid}/
            ├── email: "user@example.com"
            ├── points: 150
            ├── idNumber: 100001
            ├── createdAt: Timestamp
            └── pointHistory/ (subcollection)
                └── {auto-id}/
                    ├── points: 10
                    ├── reason: "Disposal at bin_001"
                    └── timestamp: Timestamp
```

## Flutter App Screen Flow

```
┌────────────────────┐
│   Login Screen     │
│  (main.dart)       │
└─────────┬──────────┘
          │
          ▼
┌────────────────────┐
│ Main Navigation    │
│ Bottom Tab Bar     │
├────────────────────┤
│ • Home             │─────┐
│ • Scan             │     │
│ • Rewards          │     │
│ • Education        │     │
│ • Account          │     │
└────────────────────┘     │
          │                │
          │                │
┌─────────▼──────────┐     │
│  Scan QR Screen    │     │
│ (scan_qr_screen)   │     │
├────────────────────┤     │
│ 1. Camera scanner  │     │
│ 2. Waste selector  │     │
│ 3. Firebase write  │     │
│ 4. Points award    │     │
└────────────────────┘     │
                           │
┌──────────────────────────▼────┐
│  Arduino Connect Screen       │
│  (arduino_connect_screen)     │
├───────────────────────────────┤
│  • BLE device scanner         │
│  • Servo control slider       │
│  • Distance sensor display    │
│  • Manual testing interface   │
└───────────────────────────────┘
```

## Security & Access Control

```
┌─────────────────────────────────────────────────────────────┐
│                      FIREBASE SECURITY                      │
└─────────────────────────────────────────────────────────────┘

Firestore Rules:
┌──────────────────────────────────────┐
│ match /disposals/{disposal} {        │
│   allow read: if authenticated;      │
│   allow write: if authenticated;     │
│ }                                    │
│                                      │
│ match /users/{userId} {              │
│   allow read: if userId == auth.uid; │
│   allow write: if userId == auth.uid;│
│ }                                    │
└──────────────────────────────────────┘

Realtime Database Rules:
┌──────────────────────────────────────┐
│ {                                    │
│   "rules": {                         │
│     "bins": {                        │
│       "$binId": {                    │
│         ".read": true,  // ESP32     │
│         ".write": true  // App+ESP32 │
│       }                              │
│     }                                │
│   }                                  │
│ }                                    │
└──────────────────────────────────────┘
```

---

**Generated**: October 2025  
**Project**: EcoTrack Smart Recycling System  
**Components**: Flutter + Firebase + ESP32 + Sensors
