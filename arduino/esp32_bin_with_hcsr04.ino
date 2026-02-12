#include <WiFi.h>
#include <FirebaseESP32.h>
#include <ESP32Servo.h>

// WiFi credentials
#define WIFI_SSID "YOUR_WIFI_SSID"
#define WIFI_PASSWORD "YOUR_WIFI_PASSWORD"

// Firebase credentials
#define FIREBASE_HOST "ecotrack-38a32-default-rtdb.firebaseio.com"
#define FIREBASE_AUTH "YOUR_DATABASE_SECRET"

// Bin Configuration
#define BIN_ID "bin_001"  // Change this for each bin: bin_001, bin_002, bin_003

// Pin Definitions
#define SERVO_PIN 13      // Servo motor pin
#define TRIG_PIN 5        // HC-SR04 Trigger pin
#define ECHO_PIN 18       // HC-SR04 Echo pin

// Bin Dimensions (in cm)
#define BIN_HEIGHT 50     // Total height from sensor to bottom
#define BIN_EMPTY_DISTANCE 50  // Distance when bin is empty
#define BIN_FULL_DISTANCE 5    // Distance when bin is full (leave some margin)

// Servo angles
#define SERVO_CLOSED 0
#define SERVO_OPEN 90

// Objects
Servo lidServo;
FirebaseData firebaseData;

// Variables
unsigned long lastUpdate = 0;
const unsigned long UPDATE_INTERVAL = 5000; // Update every 5 seconds
bool isOpen = false;

void setup() {
  Serial.begin(115200);
  
  // Initialize HC-SR04
  pinMode(TRIG_PIN, OUTPUT);
  pinMode(ECHO_PIN, INPUT);
  
  // Initialize Servo
  lidServo.attach(SERVO_PIN);
  lidServo.write(SERVO_CLOSED);
  
  // Connect to WiFi
  Serial.print("Connecting to WiFi");
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println("\nWiFi Connected!");
  Serial.print("IP Address: ");
  Serial.println(WiFi.localIP());
  
  // Initialize Firebase
  Firebase.begin(FIREBASE_HOST, FIREBASE_AUTH);
  Firebase.reconnectWiFi(true);
  
  // Set initial status
  String basePath = "/bins/" + String(BIN_ID);
  Firebase.setString(firebaseData, basePath + "/status", "ready");
  Firebase.setString(firebaseData, basePath + "/lidCommand", "close");
  Firebase.setInt(firebaseData, basePath + "/distance", 0);
  Firebase.setBool(firebaseData, basePath + "/isOpen", false);
  Firebase.setInt(firebaseData, basePath + "/fillLevel", 0);
  
  Serial.println("Bin initialized: " + String(BIN_ID));
}

void loop() {
  // Check for lid commands from Firebase
  String basePath = "/bins/" + String(BIN_ID);
  
  if (Firebase.getString(firebaseData, basePath + "/lidCommand")) {
    String command = firebaseData.stringData();
    
    if (command == "open" && !isOpen) {
      openLid();
    } else if (command == "close" && isOpen) {
      closeLid();
    }
  }
  
  // Update distance and fill level periodically
  if (millis() - lastUpdate >= UPDATE_INTERVAL) {
    updateDistanceAndFillLevel();
    lastUpdate = millis();
  }
  
  delay(100);
}

void openLid() {
  Serial.println("Opening lid...");
  lidServo.write(SERVO_OPEN);
  isOpen = true;
  
  String basePath = "/bins/" + String(BIN_ID);
  Firebase.setBool(firebaseData, basePath + "/isOpen", true);
  Firebase.setString(firebaseData, basePath + "/status", "open");
  
  Serial.println("Lid opened");
}

void closeLid() {
  Serial.println("Closing lid...");
  lidServo.write(SERVO_CLOSED);
  isOpen = false;
  
  String basePath = "/bins/" + String(BIN_ID);
  Firebase.setBool(firebaseData, basePath + "/isOpen", false);
  Firebase.setString(firebaseData, basePath + "/status", "ready");
  Firebase.setString(firebaseData, basePath + "/lidCommand", "close");
  
  Serial.println("Lid closed");
}

float measureDistance() {
  // Clear the trigger pin
  digitalWrite(TRIG_PIN, LOW);
  delayMicroseconds(2);
  
  // Send 10 microsecond pulse to trigger
  digitalWrite(TRIG_PIN, HIGH);
  delayMicroseconds(10);
  digitalWrite(TRIG_PIN, LOW);
  
  // Read the echo pin (timeout after 30ms)
  long duration = pulseIn(ECHO_PIN, HIGH, 30000);
  
  // Calculate distance in cm (speed of sound = 343 m/s)
  float distance = duration * 0.034 / 2;
  
  // Return 0 if no valid reading (sensor error or out of range)
  if (distance == 0 || distance > 400) {
    return -1; // Invalid reading
  }
  
  return distance;
}

int calculateFillLevel(float distance) {
  // If invalid reading, return previous value or 0
  if (distance < 0) {
    return 0;
  }
  
  // Constrain distance to valid range
  if (distance > BIN_EMPTY_DISTANCE) {
    distance = BIN_EMPTY_DISTANCE;
  }
  if (distance < BIN_FULL_DISTANCE) {
    distance = BIN_FULL_DISTANCE;
  }
  
  // Calculate fill percentage (0-100)
  // When distance is small (close to sensor), bin is full
  // When distance is large (far from sensor), bin is empty
  int fillLevel = (int)((BIN_EMPTY_DISTANCE - distance) / 
                        (BIN_EMPTY_DISTANCE - BIN_FULL_DISTANCE) * 100);
  
  // Constrain to 0-100 range
  fillLevel = constrain(fillLevel, 0, 100);
  
  return fillLevel;
}

void updateDistanceAndFillLevel() {
  float distance = measureDistance();
  
  if (distance < 0) {
    Serial.println("Invalid sensor reading");
    return;
  }
  
  int fillLevel = calculateFillLevel(distance);
  
  // Determine status based on fill level
  String status = "ready";
  if (fillLevel >= 90) {
    status = "full";
  } else if (fillLevel >= 70) {
    status = "nearly_full";
  }
  
  // Update Firebase
  String basePath = "/bins/" + String(BIN_ID);
  Firebase.setFloat(firebaseData, basePath + "/distance", distance);
  Firebase.setInt(firebaseData, basePath + "/fillLevel", fillLevel);
  
  // Only update status if lid is closed
  if (!isOpen) {
    Firebase.setString(firebaseData, basePath + "/status", status);
  }
  
  // Print to Serial for debugging
  Serial.print("Distance: ");
  Serial.print(distance);
  Serial.print(" cm | Fill Level: ");
  Serial.print(fillLevel);
  Serial.print("% | Status: ");
  Serial.println(status);
}
