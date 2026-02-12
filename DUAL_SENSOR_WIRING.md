# Dual HC-SR04 Sensor Setup for EcoTrack Smart Bin

## Overview
This configuration uses **2 HC-SR04 sensors** for better accuracy:
- **Sensor 1 (Outside)**: Detects hand approaching bin → Opens lid
- **Sensor 2 (Inside)**: Detects waste dropped in bin → Confirms disposal for points

## Components Needed
- ESP32 Development Board (x1)
- HC-SR04 Ultrasonic Sensor (x2)
- SG90 Servo Motor (x1)
- Jumper wires
- 5V Power supply (USB or external)

## Wiring Diagram

### HC-SR04 #1 (Outside - Hand Detection)
```
HC-SR04 #1     →  ESP32
───────────────────────────
VCC            →  5V
TRIG           →  GPIO 25
ECHO           →  GPIO 26
GND            →  GND
```

### HC-SR04 #2 (Inside - Waste Detection)
```
HC-SR04 #2     →  ESP32
───────────────────────────
VCC            →  5V
TRIG           →  GPIO 32
ECHO           →  GPIO 33
GND            →  GND
```

### Servo Motor
```
Servo Wire     →  ESP32
───────────────────────────
Red (VCC)      →  5V
Orange/Yellow  →  GPIO 27
Brown (GND)    →  GND
```

## Physical Installation

### Sensor 1 (Outside - Hand Detection)
**Position**: Outside front of bin, facing user
**Height**: ~10-20cm from ground
**Purpose**: Detects when user approaches bin
**Detection Range**: 0-15cm triggers lid opening

```
        [User]
          |
          ↓
    ┌─────────────┐
    │ [Sensor #1] │ ← Mount here (outside)
    │             │
    │             │
    │   Smart     │
    │    Bin      │
    │             │
    └─────────────┘
```

### Sensor 2 (Inside - Waste Detection)
**Position**: Inside bin, at the top facing down
**Height**: Mount on underside of lid or bin rim
**Purpose**: Detects waste dropped inside
**Detection Range**: <8cm confirms disposal

```
    ┌─────────────┐
    │ [Sensor #2] │ ← Mount here (inside, facing down)
    ├─────────────┤
    │             │
    │   Waste     │
    │     ↓       │
    │   [•••]     │ ← Detects objects here
    │             │
    └─────────────┘
```

## How It Works

### Step 1: Hand Detection (Sensor #1)
1. User approaches bin
2. Sensor #1 detects hand at <15cm
3. Lid opens automatically
4. Serial: `>>> SENSOR TRIGGER: Hand detected at Xcm`

### Step 2: User Disposes Waste
1. User drops waste into bin
2. Lid stays open while user is near
3. User moves away

### Step 3: Auto-Close
1. No object detected for 3 seconds
2. Lid closes automatically
3. Serial: `>>> AUTO-CLOSE: No object for 3 seconds`

### Step 4: Waste Confirmation (Sensor #2)
1. Sensor #2 detects waste inside bin at <8cm
2. Object must stay for 2 seconds
3. Confirms disposal to Firebase
4. Flutter app awards points
5. Serial: `✅ DISPOSAL CONFIRMED: Waste detected for 2 seconds`

## Serial Monitor Output

```
========== ECOTRACK SMART BIN ==========
Mode: HYBRID (Sensor + Firebase)
✓ HC-SR04 #1 initialized (GPIO 25/26) - Hand detection
✓ HC-SR04 #2 initialized (GPIO 32/33) - Waste detection
✓ Servo initialized (GPIO 27)
🔒 CLOSING LID
Connecting to WiFi: UiTM WiFi STUDENT... ✓
IP Address: 192.168.1.100
========== SYSTEM READY ==========

Waiting for objects or app commands...
Outside: 30.5 cm | Inside: 100.2 cm | Lid: CLOSED
Outside: 12.3 cm | Inside: 100.2 cm | Lid: CLOSED
>>> SENSOR TRIGGER: Hand detected at 12.3cm
🔓 OPENING LID
Outside: 10.5 cm | Inside: 25.3 cm | Lid: OPEN
Outside: 45.2 cm | Inside: 25.3 cm | Lid: OPEN
>>> AUTO-CLOSE: No object for 3 seconds
🔒 CLOSING LID
Outside: 50.1 cm | Inside: 6.5 cm | Lid: CLOSED
>>> WASTE DETECTED: Object in bin at 6.5cm
✅ DISPOSAL CONFIRMED: Waste detected for 2 seconds
📦 CONFIRMING DISPOSAL to Firebase
```

## Advantages of Dual Sensors

### Accuracy
- ✅ No false positives from hand motion
- ✅ Separate detection zones
- ✅ Better waste confirmation

### Anti-Cheat
- ✅ Must actually drop waste inside
- ✅ Can't just wave hand and get points
- ✅ 2-second confirmation prevents gaming

### Reliability
- ✅ One sensor failure doesn't break system
- ✅ Sensor #1 always works for basic operation
- ✅ Sensor #2 only for points confirmation

## Troubleshooting

### Sensor #1 not detecting hand
- Check wiring: GPIO 25 (TRIG), GPIO 26 (ECHO)
- Ensure sensor faces outward
- Test detection range (should trigger at <15cm)
- Check Serial Monitor for distance readings

### Sensor #2 not confirming disposal
- Check wiring: GPIO 32 (TRIG), GPIO 33 (ECHO)
- Ensure sensor faces downward into bin
- Object must be <8cm for 2 seconds
- Check Firebase status updates

### Both sensors interfering
- Already handled! Sensors alternate readings
- 100ms delay between measurements
- No cross-talk issues

### Power issues
- Use external 5V supply if USB isn't enough
- Both sensors + servo = ~600mA total
- Check all GND connections

## Testing Procedure

### Test 1: Sensor #1 (Hand Detection)
1. Upload code to ESP32
2. Open Serial Monitor (115200 baud)
3. Wave hand in front of bin
4. Should see: `>>> SENSOR TRIGGER: Hand detected`
5. Lid should open

### Test 2: Sensor #2 (Waste Detection)
1. Wait for lid to close
2. Place object inside bin (paper, bottle, etc.)
3. Keep object still for 2+ seconds
4. Should see: `✅ DISPOSAL CONFIRMED`
5. Check Firebase for status update

### Test 3: Full Flow
1. Approach bin → Lid opens
2. Drop waste → Lid stays open
3. Move away → Lid closes after 3 sec
4. Wait 2 seconds → Disposal confirmed
5. Check Flutter app → Points awarded

## Optional: Single Sensor Mode

If you only have **one HC-SR04**, the code will still work:
- Just use Sensor #1 connections (GPIO 25/26)
- It will detect both hand AND waste
- Less accurate but functional
- Comment out Sensor #2 initialization in code

## Power Consumption

| Component       | Current Draw |
|----------------|-------------|
| ESP32          | ~80mA       |
| HC-SR04 #1     | ~15mA       |
| HC-SR04 #2     | ~15mA       |
| Servo (idle)   | ~10mA       |
| Servo (moving) | ~500mA      |
| **Total (peak)**| **~620mA**  |

💡 Use external 5V/1A supply for reliable operation

## Next Steps

1. ✅ Wire both sensors according to diagram
2. ✅ Upload updated `ESP32_Hybrid_Sketch.ino`
3. ✅ Test each sensor individually
4. ✅ Test full disposal flow
5. ✅ Integrate with Flutter app
6. ✅ Verify points are awarded correctly

## Support

Issues? Check:
- Serial Monitor for debug output
- Firebase Console for status updates
- Wiring connections
- Power supply voltage
