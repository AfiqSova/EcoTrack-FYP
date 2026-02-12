// EcoTrack Smart Bin Code - ESP32 STANDALONE MODE (Sensor Only)
// This version works WITHOUT WiFi/Firebase - purely sensor-based
#include <ESP32Servo.h>

// Pin definitions - Adjusted for ESP32
const int trigPin = 25;     // HC-SR04 Trigger pin
const int echoPin = 26;    // HC-SR04 Echo pin  
const int servoPin = 27;   // Servo motor on GPIO 27

// Sensor parameters
const int detectionDistance = 5;  // Distance in cm to detect object
const unsigned long lidCloseDelay = 3000; // Time before lid closes

// Servo angles
const int lidOpenAngle = 90;   // Angle when lid is open
const int lidCloseAngle = 0;   // Angle when lid is closed

// Variables
Servo lidServo;
bool lidOpen = false;
unsigned long lidOpenTime = 0;

void setup() {
  Serial.begin(115200);
  
  // Initialize HC-SR04 pins
  pinMode(trigPin, OUTPUT);
  pinMode(echoPin, INPUT);
  digitalWrite(trigPin, LOW);
  
  // Initialize servo for ESP32
  ESP32PWM::allocateTimer(0);
  lidServo.setPeriodHertz(50);    // Standard 50hz servo
  lidServo.attach(servoPin, 500, 2400); // Extended pulse range
  
  // Close lid initially
  closeLid();
  
  Serial.println("EcoTrack Smart Bin Initialized");
  Serial.println("System Ready - Waiting for objects...");
}

void loop() {
  float distance = measureDistance();
  
  // Debug information
  Serial.print("Distance: ");
  Serial.print(distance);
  Serial.print(" cm | Status: ");
  Serial.println(lidOpen ? "LID OPEN" : "LID CLOSED");
  
  // Object detection logic
  if (distance > 0 && distance <= detectionDistance && !lidOpen) {
    Serial.println("Object detected - Opening lid");
    openLid();
  }
  
  // Auto-close after delay
  if (lidOpen && (millis() - lidOpenTime >= lidCloseDelay)) {
    Serial.println("Auto-closing lid");
    closeLid();
  }
  
  delay(500);
}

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

void openLid() {
  Serial.println("Opening lid...");
  lidServo.write(lidOpenAngle);
  lidOpen = true;
  lidOpenTime = millis();
}

void closeLid() {
  Serial.println("Closing lid...");
  lidServo.write(lidCloseAngle);
  lidOpen = false;
}

/*
  ========== WIRING DIAGRAM ==========
  
  ESP32 DOIT Pin  →  Component Connection
  ─────────────────────────────────────────
  GPIO 25         →  HC-SR04 TRIG (Trigger)
  GPIO 26         →  HC-SR04 ECHO
  GPIO 27         →  SG90 Servo Signal Wire (orange/yellow)
  5V              →  HC-SR04 VCC + Servo Red Wire
  GND             →  HC-SR04 GND + Servo Brown Wire
  
  ========== OPERATION ==========
  
  1. System boots with lid closed (0°)
  2. HC-SR04 continuously measures distance
  3. When object detected within 15cm:
     → Lid opens to 90°
     → Timer starts
  4. If object still present, timer resets
  5. When object removed for 3 seconds:
     → Lid auto-closes to 0°
  
  ========== NO APP INTEGRATION ==========
  
  This version is standalone - no points, no Firebase.
  For full integration with Flutter app, use:
  ESP32_Hybrid_Sketch.ino
  
  ========== ADVANTAGES ==========
  
  ✓ Simple and reliable
  ✓ No WiFi needed
  ✓ No configuration required
  ✓ Works offline
  ✓ Lower power consumption
  
  ========== LIMITATIONS ==========
  
  ✗ No points tracking
  ✗ No app control
  ✗ No usage analytics
  ✗ No remote monitoring
  
  For a complete IoT solution with app integration,
  see: ESP32_Hybrid_Sketch.ino
*/
