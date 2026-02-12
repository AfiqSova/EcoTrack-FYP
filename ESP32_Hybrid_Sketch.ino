// EcoTrack Smart Bin Code - ESP32 HYBRID MODE (Lightweight)
// Works standalone (HC-SR04 sensor) AND with Firebase HTTP requests
#include <ESP32Servo.h>
#include <WiFi.h>
#include <HTTPClient.h>

// ========== CONFIGURATION ==========
// WiFi credentials (optional - leave as is for sensor-only mode)
// OPTION 1: University WiFi (may not work if requires portal login)
// const char* WIFI_SSID = "UiTM WiFi STUDENT";
// const char* WIFI_PASSWORD = "2023197509";

// OPTION 2: Mobile Hotspot (recommended for testing)
const char* WIFI_SSID = "Afiq";  // Change this to match your hotspot name!
const char* WIFI_PASSWORD = "KIMJONGUN2";  // Change this!

// Firebase Realtime Database URL (optional)
// Format: https://YOUR-PROJECT-default-rtdb.REGION.firebasedatabase.app/bins/bin_001/lidCommand.json
String FIREBASE_URL = "https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/bins/bin_001/lidCommand.json";
#define BIN_ID "bin_001"

// Pin definitions - Adjusted for ESP32
const int trigPin = 25;     // HC-SR04 Trigger pin
const int echoPin = 26;     // HC-SR04 Echo pin
const int servoPin = 27;    // Servo motor on GPIO 27

// Sensor parameters
const int detectionDistance = 5;      // Distance in cm to detect object
const unsigned long lidCloseDelay = 8000;  // Time before lid closes (8 seconds)

// Servo angles
const int lidOpenAngle = 90;   // Angle when lid is open
const int lidCloseAngle = 0;   // Angle when lid is closed

// Distance tracking for debug (fill-level reporting removed)
float lastDistanceCm = 0;

// ========== GLOBAL OBJECTS ==========
Servo lidServo;
HTTPClient http;
bool wifiEnabled = false;

// ========== STATE VARIABLES ==========
bool lidOpen = false;
unsigned long lidOpenTime = 0;
unsigned long lastFirebaseCheck = 0;
const unsigned long firebaseCheckInterval = 500;  // Check Firebase every 500ms
bool wasteDetected = false;
unsigned long disposalStartTime = 0;
const unsigned long disposalConfirmTime = 2000;  // 2 seconds to confirm disposal

// ========== HEARTBEAT VARIABLES ==========
unsigned long lastHeartbeat = 0;
const unsigned long heartbeatInterval = 5000;  // Send heartbeat every 5 seconds
unsigned long heartbeatCounter = 0;  // Increments with each heartbeat

// ========== ANTI-CHEAT VARIABLES ==========
unsigned long lastDisposalTime = 0;
int rapidDisposalCount = 0;
unsigned long rapidDisposalWindowStart = 0;
const unsigned long rapidDisposalWindow = 60000; // 1 minute window
const int maxDisposalsPerMinute = 3; // Maximum 3 disposals per minute
String currentUserId = ""; // Will be set when app opens lid
bool lidOpenedByApp = false;

// ========== SETUP ==========
void setup() {
  Serial.begin(115200);
  delay(1000);
  
  Serial.println("\n========== ECOTRACK SMART BIN ==========");
  Serial.println("Mode: HYBRID (Sensor + Firebase)");
  
  // Initialize HC-SR04 sensor
  pinMode(trigPin, OUTPUT);
  pinMode(echoPin, INPUT);
  digitalWrite(trigPin, LOW);
  Serial.println("✓ HC-SR04 initialized (GPIO 25/26)");
  
  // Initialize servo for ESP32
  ESP32PWM::allocateTimer(0);
  lidServo.setPeriodHertz(50);    // Standard 50hz servo
  lidServo.attach(servoPin, 500, 2400); // Extended pulse range
  Serial.println("✓ Servo initialized (GPIO 27)");
  
  // Close lid initially
  closeLid();
  
  // Connect to WiFi (only if credentials provided)
  if (String(WIFI_SSID).length() > 0) {
    connectToWiFi();
    wifiEnabled = (WiFi.status() == WL_CONNECTED);
  } else {
    Serial.println("⚠ WiFi disabled - Running in SENSOR-ONLY mode");
    wifiEnabled = false;
  }
  
  // Set initial status in Firebase
  if (wifiEnabled && FIREBASE_URL.length() > 0) {
    String statusUrl = FIREBASE_URL;
    statusUrl.replace("lidCommand", "status");
    Serial.println("📤 Setting initial status to 'ready'");
    http.begin(statusUrl);
    int httpCode = http.PUT("\"ready\"");
    Serial.println("✅ Initial status set - HTTP Code: " + String(httpCode));
    http.end();
  }
  
  Serial.println("========== SYSTEM READY ==========\n");
  Serial.println("Waiting for objects or app commands...");
}

// ========== MAIN LOOP ==========
void loop() {
  // Measure distance from sensor
  float distance = measureDistance();

  if (distance > 0) {
    lastDistanceCm = distance;
  }
  
  // Debug information every second
  static unsigned long lastDebug = 0;
  if (millis() - lastDebug > 1000) {
    Serial.print("Distance: ");
    Serial.print(distance);
    Serial.print(" cm | Lid: ");
    Serial.println(lidOpen ? "OPEN" : "CLOSED");
    lastDebug = millis();
  }
  
  // TRIGGER 1: Hand detection - opens lid
  if (distance > 0 && distance <= detectionDistance && !lidOpen) {
    Serial.println(">>> SENSOR TRIGGER: Hand detected at " + String(distance) + "cm");
    openLid();
  }
  
  // TRIGGER 2: Firebase app command (check periodically)
  if (wifiEnabled && FIREBASE_URL.length() > 0 &&
      millis() - lastFirebaseCheck > firebaseCheckInterval) {
    checkFirebaseCommand();
    lastFirebaseCheck = millis();
  }
  
  // HEARTBEAT: Send periodic status to Firebase
  if (wifiEnabled && FIREBASE_URL.length() > 0 &&
      millis() - lastHeartbeat > heartbeatInterval) {
    sendHeartbeat();
    lastHeartbeat = millis();
  }
  
  // AUTO-CLOSE: Close lid after delay if no nearby objects
  if (lidOpen) {
    if (distance > detectionDistance || distance == -1) {
      // No object detected, check if delay has passed
      if (millis() - lidOpenTime >= lidCloseDelay) {
        Serial.println(">>> AUTO-CLOSE: No object for " + String(lidCloseDelay/1000) + " seconds");
        closeLid();
        // After closing, confirm disposal
        Serial.println("✅ DISPOSAL CONFIRMED");
        confirmDisposal();
      }
    } else {
      // Object still present, reset timer
      lidOpenTime = millis();
    }
  }
  
  delay(100);  // Loop every 100ms
}

// ========== DISTANCE MEASUREMENT ==========
float measureDistance() {
  // Clear trigger
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);
  
  // Send 10us pulse
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);
  
  // Read echo with timeout
  long duration = pulseIn(echoPin, HIGH, 30000);
  
  if (duration == 0) {
    return -1; // No echo received
  }
  
  // Calculate distance in cm
  float distance = duration * 0.034 / 2;
  return distance;
}

// ========== FIREBASE COMMAND CHECK (HTTP) ==========
void checkFirebaseCommand() {
  if (WiFi.status() != WL_CONNECTED) return;
  
  http.begin(FIREBASE_URL);
  int httpCode = http.GET();
  
  if (httpCode == HTTP_CODE_OK) {
    String payload = http.getString();
    payload.trim();
    payload.replace("\"", "");  // Remove quotes from JSON
    
    if (payload == "OPEN" && !lidOpen) {
      Serial.println("\n>>> FIREBASE TRIGGER: OPEN command received");
      openLid();
      
      // Clear command after processing
      http.begin(FIREBASE_URL);
      http.PUT("\"\"");  // Set to empty string
      http.end();
    }
  }
  http.end();
}

// ========== LID CONTROL ==========
void openLid() {
  Serial.println("🔓 OPENING LID");
  lidServo.write(lidOpenAngle);
  lidOpen = true;
  lidOpenTime = millis();
  
  // Update Firebase status
  if (wifiEnabled && FIREBASE_URL.length() > 0) {
    String statusUrl = FIREBASE_URL;
    statusUrl.replace("lidCommand", "status");
    Serial.println("  📤 Sending status 'open' to: " + statusUrl);
    
    http.begin(statusUrl);
    int httpCode = http.PUT("\"open\"");
    Serial.println("  ✅ Response code: " + String(httpCode));
    
    if (httpCode > 0) {
      String response = http.getString();
      Serial.println("  📥 Response: " + response);
    }
    http.end();
  } else {
    Serial.println("  ⚠️ Cannot update Firebase - WiFi: " + String(wifiEnabled) + " | URL: " + String(FIREBASE_URL.length()));
  }
}

void closeLid() {
  Serial.println("🔒 CLOSING LID");
  lidServo.write(lidCloseAngle);
  lidOpen = false;
  
  // Update Firebase status
  if (wifiEnabled && FIREBASE_URL.length() > 0) {
    String statusUrl = FIREBASE_URL;
    statusUrl.replace("lidCommand", "status");
    Serial.println("  📤 Sending status 'closed' to: " + statusUrl);
    
    http.begin(statusUrl);
    int httpCode = http.PUT("\"closed\"");
    Serial.println("  ✅ Response code: " + String(httpCode));
    
    if (httpCode > 0) {
      String response = http.getString();
      Serial.println("  📥 Response: " + response);
    }
    http.end();
  }
}

void confirmDisposal() {
  Serial.println("📦 CONFIRMING DISPOSAL to Firebase");
  
  // Anti-cheat: Check for rapid disposals
  checkRapidDisposals();
  
  // Update Firebase with disposal confirmation
  if (wifiEnabled && FIREBASE_URL.length() > 0) {
    String statusUrl = FIREBASE_URL;
    statusUrl.replace("lidCommand", "status");
    Serial.println("  📍 URL: " + statusUrl);
    
    http.begin(statusUrl);
    int httpCode = http.PUT("\"disposal_confirmed\"");
    Serial.println("  ✅ PUT disposal_confirmed - HTTP Code: " + String(httpCode));
    
    if (httpCode > 0) {
      String response = http.getString();
      Serial.println("  📥 Response: " + response);
    } else {
      Serial.println("  ❌ HTTP Error: " + http.errorToString(httpCode));
    }
    http.end();
    
    // Reset status after 1 second to allow next disposal
    delay(1000);
    http.begin(statusUrl);
    httpCode = http.PUT("\"ready\"");
    Serial.println("  🔄 PUT ready - HTTP Code: " + String(httpCode));
    http.end();
    
    // Update last disposal time
    lastDisposalTime = millis();
  } else {
    Serial.println("  ⚠️ WiFi not enabled or FIREBASE_URL empty!");
    Serial.println("  WiFi enabled: " + String(wifiEnabled));
    Serial.println("  URL length: " + String(FIREBASE_URL.length()));
  }
}

// ========== HEARTBEAT ==========
void sendHeartbeat() {
  heartbeatCounter++;  // Increment counter each heartbeat
  
  // Send status
  String statusUrl = FIREBASE_URL;
  statusUrl.replace("lidCommand", "status");
  
  String status = lidOpen ? "open" : "ready";
  Serial.println("💓 Heartbeat #" + String(heartbeatCounter) + ": Sending status '" + status + "'");
  
  http.begin(statusUrl);
  int httpCode = http.PUT("\"" + status + "\"");
  
  if (httpCode > 0) {
    Serial.println("  ✓ Status sent - HTTP: " + String(httpCode));
  }
  http.end();
  
  // Send heartbeat counter (app uses this to detect if ESP32 is active)
  String counterUrl = FIREBASE_URL;
  counterUrl.replace("lidCommand", "heartbeat");
  
  http.begin(counterUrl);
  httpCode = http.PUT(String(heartbeatCounter));
  
  if (httpCode > 0) {
    Serial.println("  ✓ Heartbeat counter: " + String(heartbeatCounter) + " - HTTP: " + String(httpCode));
  } else {
    Serial.println("  ✗ Heartbeat failed: " + http.errorToString(httpCode));
  }
  http.end();
}

// ========== ANTI-CHEAT DETECTION ==========
void checkRapidDisposals() {
  unsigned long currentTime = millis();
  
  // Check if this is a rapid disposal (less than 10 seconds since last)
  if (lastDisposalTime > 0 && (currentTime - lastDisposalTime) < 10000) {
    Serial.println("⚠️ RAPID DISPOSAL DETECTED!");
    logSuspiciousActivity("rapid_disposals", "Disposal within 10 seconds of previous");
    
    // Count rapid disposals in the current window
    if (currentTime - rapidDisposalWindowStart < rapidDisposalWindow) {
      rapidDisposalCount++;
    } else {
      // New window
      rapidDisposalWindowStart = currentTime;
      rapidDisposalCount = 1;
    }
    
    // Flag if exceeds threshold
    if (rapidDisposalCount > maxDisposalsPerMinute) {
      Serial.println("🚨 SUSPICIOUS: Too many disposals in short time!");
      logSuspiciousActivity("excessive_disposals", 
        String("More than ") + maxDisposalsPerMinute + " disposals in 1 minute");
    }
  }
}

void checkScanWithoutDisposal() {
  // If lid was opened by app but closed without actual usage (no sensor detection)
  if (lidOpenedByApp && !wasteDetected) {
    Serial.println("⚠️ SCAN WITHOUT DISPOSAL DETECTED!");
    logSuspiciousActivity("scan_without_disposal", "QR scanned but bin not used");
  }
  lidOpenedByApp = false;
  wasteDetected = false;
}

void logSuspiciousActivity(String type, String description) {
  if (!wifiEnabled || FIREBASE_URL.length() == 0) return;
  
  Serial.println("📝 Logging suspicious activity: " + type);
  
  // Build suspicious activity URL
  String suspiciousUrl = "https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/suspicious_activity.json";
  
  // Create JSON payload
  String jsonPayload = "{";
  jsonPayload += "\"type\":\"" + type + "\",";
  jsonPayload += "\"description\":\"" + description + "\",";
  jsonPayload += "\"binId\":\"" + String(BIN_ID) + "\",";
  jsonPayload += "\"timestamp\":{\".\
sv\":\"timestamp\"},";
  jsonPayload += "\"userId\":\"" + currentUserId + "\"";
  jsonPayload += "}";
  
  http.begin(suspiciousUrl);
  http.addHeader("Content-Type", "application/json");
  int httpCode = http.POST(jsonPayload);
  
  if (httpCode > 0) {
    Serial.println("  ✅ Suspicious activity logged - HTTP Code: " + String(httpCode));
  } else {
    Serial.println("  ❌ Failed to log - HTTP Code: " + String(httpCode));
  }
  http.end();
}

// ========== WIFI CONNECTION ==========
void connectToWiFi() {
  Serial.println("🌐 WiFi Configuration:");
  Serial.println("  SSID: '" + String(WIFI_SSID) + "'");
  Serial.println("  Password length: " + String(strlen(WIFI_PASSWORD)));
  
  Serial.print("Connecting to WiFi: " + String(WIFI_SSID));
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  
  int tries = 0;
  while (WiFi.status() != WL_CONNECTED && tries < 30) {
    Serial.print(".");
    delay(500);
    tries++;
    
    // Show WiFi status every 5 tries
    if (tries % 5 == 0) {
      Serial.print(" [Status: ");
      Serial.print(WiFi.status());
      Serial.print("] ");
    }
  }
  
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println(" ✓");
    Serial.println("✅ WiFi Connected!");
    Serial.println("  IP Address: " + WiFi.localIP().toString());
    Serial.println("  Signal Strength (RSSI): " + String(WiFi.RSSI()) + " dBm");
  } else {
    Serial.println(" ✗");
    Serial.println("❌ WiFi connection failed!");
    Serial.print("  Final Status Code: ");
    Serial.println(WiFi.status());
    Serial.println("  Status Codes: 0=IDLE, 1=NO_SSID, 3=CONNECTED, 4=FAILED, 6=DISCONNECTED");
    Serial.println("  Possible issues:");
    Serial.println("    - Wrong SSID or password");
    Serial.println("    - Network is 5GHz (ESP32 only supports 2.4GHz)");
    Serial.println("    - Network is out of range");
    Serial.println("    - Network requires additional authentication");
    Serial.println("⚠ Running in SENSOR-ONLY mode");
  }
}

/*
  ========== QUICK START ==========
  
  OPTION 1: SENSOR-ONLY MODE (No WiFi/Firebase) ✅ WORKS NOW!
  - Leave WIFI_SSID empty (already set)
  - Upload to ESP32
  - Wave hand near sensor → lid opens automatically
  - No configuration needed!
  
  OPTION 2: HYBRID MODE (Sensor + App)
  1. Update these lines:
     WIFI_SSID = "YourWiFiName";
     WIFI_PASSWORD = "YourWiFiPassword";
     FIREBASE_URL = "https://yourproject.firebaseio.com/bins/bin_001/lidCommand.json";
  
  2. Firebase Setup:
     - Firebase Console → Realtime Database → Create
     - Database Rules → Set to test mode:
       {
         "rules": {
           ".read": true,
           ".write": true
         }
       }
     - Copy database URL
  
  3. Upload to ESP32
  4. Both sensor AND app will work!
  
  ========== OPERATION MODES ==========
  
  1. SENSOR MODE (Always Active):
     - User approaches bin (distance < 15cm)
     - Lid opens automatically
     - Lid stays open while user is near
     - Auto-closes 3 seconds after user leaves
  
  2. APP MODE (When WiFi Connected):
     - User scans QR code in Flutter app
     - App sends "OPEN" command to Firebase
     - ESP32 detects command via HTTP GET
     - Same auto-close behavior
  
  3. HYBRID MODE (Both):
     - Works with or without WiFi
     - Standalone operation if WiFi fails
     - App-triggered when connected
  
  ========== WIRING DIAGRAM ==========
  
  ESP32 Pin  →  Component
  GPIO 25    →  HC-SR04 TRIG
  GPIO 26    →  HC-SR04 ECHO
  GPIO 27    →  Servo Signal (orange/yellow wire)
  5V         →  HC-SR04 VCC + Servo Red Wire
  GND        →  HC-SR04 GND + Servo Brown Wire
  
  ========== TROUBLESHOOTING ==========
  
  Arduino IDE freezes while compiling:
  ✅ FIXED! This version uses HTTPClient instead of heavy Firebase library
  
  Servo doesn't move:
  - Check 5V power supply (needs ~500mA)
  - Verify GPIO 27 connection
  - Try different pulse range: lidServo.attach(27, 1000, 2000)
  
  HC-SR04 shows -1 or 0:
  - Check TRIG/ECHO wiring
  - Ensure sensor has clear line of sight
  - Add 330Ω resistor on ECHO pin if needed
  
  WiFi won't connect:
  - Verify SSID/password
  - Use 2.4GHz network (ESP32 doesn't support 5GHz)
  
  Firebase not working:
  - Check FIREBASE_URL format (must end with .json)
  - Verify Database Rules allow read/write
  - Test URL in browser first
  
  ========== NO LIBRARIES NEEDED! ==========
  
  Built-in libraries only:
  ✓ ESP32Servo (install from Library Manager)
  ✓ WiFi (built-in)
  ✓ HTTPClient (built-in)
  
  NO Firebase library needed = fast compilation!
  
  ========== NEXT STEPS ==========
  
  1. Upload this code AS-IS (sensor-only mode works!)
  2. Test sensor by approaching bin
  3. Optional: Add WiFi credentials for app integration
  4. Verify both modes work!
*/
