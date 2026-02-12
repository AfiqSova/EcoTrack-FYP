/*
  ===== ECOTRACK BIN CONTROLLER - ESP32 =====
  
  Simplified version for Firebase Realtime Database
  
  Features:
  - Listens to Firebase for OPEN_LID command
  - Controls SG90 servo to open/close bin lid
  - Reads HC-SR04 ultrasonic sensor for proximity
  - Auto-closes lid after no motion detected
  - Sends status updates back to Firebase
  
  Hardware Setup:
  - ESP32 DOIT (WiFi + Bluetooth)
  - SG90 Servo: GPIO 4 (PWM)
  - HC-SR04 Ultrasonic:
      TRIG (trigger) → GPIO 5
      ECHO (echo)    → GPIO 18
  - 5V and GND from USB/breadboard
  
  Dependencies:
  - Firebase Arduino Client Library by Mobizt
  - Servo (built-in)
  
  Installation:
  1. Arduino IDE → Sketch → Include Library → Manage Libraries
  2. Search "Firebase Arduino" by Mobizt
  3. Install the library
  4. Tools → Manage Boards → search "esp32" → install by Espressif
  5. Select Tools → Board → ESP32 → DOIT ESP32 DEVKIT V1
*/

#include <WiFi.h>
#include <FirebaseESP32.h>
#include <Servo.h>

// ========== CONFIGURATION ==========
#define SSID "YOUR_SSID"
#define PASSWORD "YOUR_PASSWORD"
#define FIREBASE_HOST "YOUR_PROJECT.firebaseio.com"
#define FIREBASE_AUTH "YOUR_DATABASE_SECRET"
#define BIN_ID "bin_001"

// GPIO Pins
#define SERVO_PIN 4      // PWM for servo
#define TRIG_PIN 5       // HC-SR04 trigger
#define ECHO_PIN 18      // HC-SR04 echo

// Servo angles
#define LID_OPEN 180
#define LID_CLOSED 90

// Sensor config
#define PROXIMITY_THRESHOLD 5  // cm (consider user present)
#define AUTO_CLOSE_DELAY 3000   // ms (3 seconds)
#define CHECK_INTERVAL 500      // ms

// ========== GLOBAL OBJECTS ==========
Servo lidServo;
FirebaseData firebaseData;

// ========== STATE VARIABLES ==========
bool lidOpen = false;
unsigned long lastMotionTime = 0;
unsigned long lastCheckTime = 0;

// ========== SETUP ==========
void setup() {
  Serial.begin(115200);
  delay(2000);
  
  Serial.println("\n\n========== ECOTRACK BIN STARTING ==========");
  
  // Initialize servo
  lidServo.attach(SERVO_PIN, 1000, 2000);  // PWM range for servo
  lidServo.write(LID_CLOSED);
  Serial.println("✓ Servo initialized (GPIO 4)");
  
  // Initialize sensor pins
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  digitalWrite(TRIG_PIN, LOW);
  Serial.println("✓ Sensor pins initialized (TRIG=5, ECHO=18)");
  
  // Connect to WiFi
  connectToWiFi();
  
  // Initialize Firebase
  Firebase.begin(FIREBASE_HOST, FIREBASE_AUTH);
  Firebase.reconnectWiFi(true);
  Serial.println("✓ Firebase initialized");
  
  Serial.println("========== READY TO RECYCLE ==========\n");
}

// ========== MAIN LOOP ==========
void loop() {
  // Check Firebase for new commands every 500ms
  if (millis() - lastCheckTime > CHECK_INTERVAL) {
    checkFirebaseCommand();
    lastCheckTime = millis();
  }
  
  // Monitor proximity sensor when lid is open
  if (lidOpen) {
    long distance = readDistanceSensor();
    
    if (distance < PROXIMITY_THRESHOLD) {
      // User detected, reset timer
      lastMotionTime = millis();
      Serial.println("→ User present (distance: " + String(distance) + "cm)");
    } else {
      // Check if enough time has passed to auto-close
      if (millis() - lastMotionTime > AUTO_CLOSE_DELAY) {
        closeLid();
      }
    }
  }
  
  delay(100);
}

// ========== FIREBASE COMMAND CHECK ==========
void checkFirebaseCommand() {
  // Path: /bins/bin_001/lidCommand
  String path = "/bins/" + String(BIN_ID) + "/lidCommand";
  
  if (Firebase.getString(firebaseData, path)) {
    String command = firebaseData.stringData();
    
    if (command == "OPEN" && !lidOpen) {
      Serial.println("\n>>> FIREBASE COMMAND: OPEN");
      openLid();
      lastMotionTime = millis();  // Start timer
      
      // Clear command after processing
      Firebase.setString(firebaseData, path, "");
    }
  } else {
    // Firebase error (optional logging)
    // Serial.println("Firebase read error: " + firebaseData.errorReason());
  }
}

// ========== LID CONTROL ==========
void openLid() {
  Serial.println("🔓 OPENING LID");
  lidServo.write(LID_OPEN);
  lidOpen = true;
  
  // Update status in Firebase
  String statusPath = "/bins/" + String(BIN_ID) + "/status";
  Firebase.setString(firebaseData, statusPath, "open");
  
  delay(300);  // Wait for servo to move
}

void closeLid() {
  Serial.println("🔒 CLOSING LID (auto-close triggered)");
  lidServo.write(LID_CLOSED);
  lidOpen = false;
  
  // Update status in Firebase
  String statusPath = "/bins/" + String(BIN_ID) + "/status";
  Firebase.setString(firebaseData, statusPath, "closed");
  
  delay(300);
}

// ========== SENSOR READING ==========
long readDistanceSensor() {
  // Send 10µs pulse to trigger pin
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);
  
  // Measure echo pulse duration
  long duration = pulseIn(ECHO_PIN, HIGH, 30000);  // 30ms timeout
  
  // Convert to distance: speed of sound = 343 m/s = 0.0343 cm/µs
  // Total distance = 2x (roundtrip), so: distance = duration * 0.0343 / 2
  long distance = duration * 0.0343 / 2;
  
  return distance;
}

// ========== WIFI CONNECT ==========
void connectToWiFi() {
  Serial.print("Connecting to WiFi: " + String(SSID));
  WiFi.mode(WIFI_STA);
  WiFi.begin(SSID, PASSWORD);
  
  int tries = 0;
  while (WiFi.status() != WL_CONNECTED && tries < 20) {
    Serial.print(".");
    delay(500);
    tries++;
  }
  
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println(" ✓");
    Serial.println("IP: " + WiFi.localIP().toString());
  } else {
    Serial.println(" ✗ Failed to connect!");
    Serial.println("Check SSID and PASSWORD");
  }
}

// ========== OPTIONAL: BLE SETUP FOR MANUAL TESTING ==========
/*
  Uncomment to add BLE support for manual control via Flutter BLE app
  
  #include <BLEDevice.h>
  #include <BLEServer.h>
  #include <BLEUtils.h>
  #include <BLE2902.h>
  
  void initBLE() {
    BLEDevice::init("EcoTrack-Bin");
    BLEServer *pServer = BLEDevice::createServer();
    BLEService *pService = pServer->createService("12345678-1234-5678-1234-56789abcdef0");
    
    BLECharacteristic *pRxChar = pService->createCharacteristic(
      "87654321-4321-8765-4321-0fedcba98765",
      BLECharacteristic::PROPERTY_WRITE
    );
    
    pService->start();
    pServer->getAdvertising()->start();
  }
*/

