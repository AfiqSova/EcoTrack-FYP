# HC-SR04 Ultrasonic Sensor Setup Guide

This guide explains how to add HC-SR04 ultrasonic sensors to your EcoTrack smart bins for real-time fill level monitoring.

## 📋 Hardware Requirements

### For Each Bin:
- **ESP32 Development Board** (already installed)
- **HC-SR04 Ultrasonic Sensor** (1 per bin)
- **Servo Motor SG90** (already installed)
- **Jumper Wires** (4 per sensor: VCC, GND, TRIG, ECHO)
- **Mounting Bracket** (to position sensor at bin top)
- **5V Power Supply** (or USB power for ESP32)

### Total for 3 Bins:
- 3x HC-SR04 sensors
- 12x jumper wires
- 3x mounting brackets

## 🔧 Hardware Connections

### HC-SR04 to ESP32 Pin Configuration:

| HC-SR04 Pin | ESP32 Pin | Wire Color (suggested) |
|-------------|-----------|------------------------|
| VCC         | 5V        | Red                    |
| GND         | GND       | Black                  |
| TRIG        | GPIO 5    | Yellow                 |
| ECHO        | GPIO 18   | Green                  |

### Complete ESP32 Pin Assignment:
```
ESP32 Pins:
- GPIO 5  → HC-SR04 TRIG
- GPIO 13 → Servo Signal (already connected)
- GPIO 18 → HC-SR04 ECHO
- 5V      → HC-SR04 VCC + Servo VCC
- GND     → HC-SR04 GND + Servo GND
```

## 🛠️ Physical Installation

### Step 1: Sensor Mounting
1. Mount HC-SR04 at the **top center** of the bin
2. Position sensor facing **straight down** toward the bottom
3. Ensure sensor is **level and stable** (use mounting bracket)
4. Keep sensor at least 5cm from the bin opening

### Step 2: Wiring
1. Connect HC-SR04 to ESP32 following pin configuration above
2. Use **short wires** to minimize interference
3. Secure wires with cable ties to prevent movement
4. Test connections with multimeter (continuity check)

### Step 3: Calibration
Measure your bin dimensions:
```
BIN_HEIGHT: Total internal height of bin (e.g., 50cm)
BIN_EMPTY_DISTANCE: Distance from sensor to empty bin bottom (e.g., 50cm)
BIN_FULL_DISTANCE: Minimum distance when bin is full (e.g., 5cm)
```

**Important**: Update these values in `esp32_bin_with_hcsr04.ino`:
```cpp
#define BIN_HEIGHT 50              // Your bin height in cm
#define BIN_EMPTY_DISTANCE 50      // Distance when empty
#define BIN_FULL_DISTANCE 5        // Distance when full
```

## 💻 Software Setup

### Step 1: Configure Arduino Code

1. Open `arduino/esp32_bin_with_hcsr04.ino` in Arduino IDE
2. Update WiFi credentials:
```cpp
#define WIFI_SSID "Your_WiFi_Name"
#define WIFI_PASSWORD "Your_WiFi_Password"
```

3. Update Firebase configuration:
```cpp
#define FIREBASE_HOST "your-project.firebaseio.com"
#define FIREBASE_AUTH "your-database-secret"
```

4. Set your bin ID:
```cpp
const String BIN_ID = "bin_001";  // Change for each bin
```

5. Calibrate bin dimensions (from Step 3 above)

### Step 2: Upload Code to ESP32

1. Connect ESP32 to computer via USB
2. Select board: **Tools → Board → ESP32 Dev Module**
3. Select correct COM port: **Tools → Port → COM#**
4. Click **Upload** button
5. Wait for "Done uploading" message

### Step 3: Test Sensor

1. Open Serial Monitor: **Tools → Serial Monitor**
2. Set baud rate: **115200**
3. You should see:
```
Connecting to WiFi...
WiFi connected
IP: 192.168.x.x
Connected to Firebase
Distance: 48.5 cm
Fill Level: 3%
Status: ready
```

4. Test by adding/removing items:
   - Empty bin: ~50cm distance, 0-5% fill
   - Half full: ~27cm distance, 45-55% fill
   - Nearly full: ~15cm distance, 70-80% fill
   - Full: ~5cm distance, 90-100% fill

## 📱 Firebase Integration

### Firebase Realtime Database Structure:
```json
{
  "bins": {
    "bin_001": {
      "distance": 48.5,          // Distance in cm
      "fillLevel": 3,            // Fill percentage (0-100)
      "status": "ready",         // Status: ready/nearly_full/full
      "isOpen": false,           // Lid state
      "lidCommand": null         // Command from app
    }
  }
}
```

### Data Update Frequency:
- **Every 5 seconds** (adjustable in code)
- Automatic status updates based on fill level
- Real-time sync to Flutter app

## 📊 Flutter App Display

The Bin Locator screen now shows:
- **Fill Level Progress Bar** (color-coded)
- **Fill Percentage** (large number display)
- **Status Badge** (Ready/Nearly Full/Full)
- **Distance Reading** (in centimeters)
- **Status Message** (actionable information)

### Color Coding:
- 🟢 **Green** (0-69%): Bin ready for use
- 🟠 **Orange** (70-89%): Nearly full, schedule collection
- 🔴 **Red** (90-100%): Full, needs immediate attention

## 🔍 Troubleshooting

### Problem: No Distance Reading
**Solutions:**
- Check wiring connections (TRIG, ECHO, VCC, GND)
- Verify sensor is powered (5V not 3.3V)
- Test sensor with multimeter
- Try different GPIO pins if interference

### Problem: Erratic Readings
**Solutions:**
- Ensure sensor is mounted level and stable
- Check for obstacles in sensor path
- Increase measurement delay in code
- Shield sensor from direct sunlight/heat

### Problem: Wrong Fill Percentage
**Solutions:**
- Recalibrate BIN_EMPTY_DISTANCE and BIN_FULL_DISTANCE
- Measure actual bin height accurately
- Check if trash is directly under sensor
- Update formula in `calculateFillLevel()` if needed

### Problem: Not Updating Firebase
**Solutions:**
- Check WiFi connection (Serial Monitor)
- Verify Firebase credentials (HOST and AUTH)
- Check Firebase security rules allow writes
- Ensure internet connectivity

### Problem: Flutter App Not Showing Data
**Solutions:**
- Check Firebase Realtime Database path: `bins/{binId}`
- Verify bin ID matches in Arduino code and Firestore
- Restart Flutter app
- Check Firebase Database rules allow reads

## 📐 Fill Level Calculation

### Formula:
```cpp
fillLevel = ((BIN_EMPTY_DISTANCE - currentDistance) / 
             (BIN_EMPTY_DISTANCE - BIN_FULL_DISTANCE)) * 100
```

### Example:
```
Empty distance: 50 cm
Full distance: 5 cm
Current distance: 27 cm

Fill Level = ((50 - 27) / (50 - 5)) × 100
           = (23 / 45) × 100
           = 51%
```

### Status Thresholds:
- **0-69%**: Status = "ready"
- **70-89%**: Status = "nearly_full"
- **90-100%**: Status = "full"

## 🚀 Deployment Checklist

- [ ] All HC-SR04 sensors purchased
- [ ] Sensors physically installed in bins
- [ ] Wiring completed and tested
- [ ] Bin dimensions measured and recorded
- [ ] Arduino code configured with correct credentials
- [ ] Code uploaded to all 3 ESP32s
- [ ] Serial Monitor tested for each bin
- [ ] Firebase Realtime Database verified
- [ ] Flutter app updated and tested
- [ ] Fill level readings accurate for all bins
- [ ] Color indicators working correctly
- [ ] Staff trained on monitoring system

## 📞 Support

For issues or questions:
1. Check Serial Monitor output for ESP32 logs
2. Verify Firebase Console for data updates
3. Test sensor with multimeter
4. Review Arduino code comments for details

## 🔄 Maintenance

### Weekly:
- Check sensor cleanliness (dust can affect readings)
- Verify WiFi connectivity
- Test fill level accuracy

### Monthly:
- Recalibrate distances if needed
- Check wire connections
- Update firmware if improvements available

### When Needed:
- Replace sensor if damaged
- Adjust mounting if sensor moves
- Update Firebase rules if security changes

---

**Version**: 1.0  
**Last Updated**: 2024  
**Hardware**: ESP32 + HC-SR04 + SG90 Servo  
**Software**: Arduino IDE, Flutter, Firebase
