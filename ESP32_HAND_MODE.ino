// EcoTrack - HAND TRIGGER MODE
// User scans QR → Holds hand 2-3s → Lid opens → Dispose → Get points

#include <ESP32Servo.h>
#include <WiFi.h>
#include <HTTPClient.h>

const char* WIFI_SSID = "Afiq";
const char* WIFI_PASSWORD = "KIMJONGUN1";
String FIREBASE_URL = "https://ecotrack-38a32-default-rtdb.asia-southeast1.firebasedatabase.app/bins/bin_002/";

const int trigPin = 25, echoPin = 26, servoPin = 27;
const int handDistance = 5, wasteDistance = 15;
const unsigned long handHoldTime = 2500, lidOpenTime = 10000;

Servo lidServo;
HTTPClient http;
bool wifiOK = false;

enum State { IDLE, WAITING_HAND, LID_OPEN };
State state = IDLE;
String userId = "";
unsigned long handStart = 0, lidStart = 0;
bool wasteDetected = false;

void setup() {
  Serial.begin(115200);
  pinMode(trigPin, OUTPUT);
  pinMode(echoPin, INPUT);
  
  ESP32PWM::allocateTimer(0);
  lidServo.setPeriodHertz(50);
  lidServo.attach(servoPin, 500, 2400);
  lidServo.write(0);
  
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  Serial.print("Connecting");
  while (WiFi.status() != WL_CONNECTED && millis() < 15000) {
    delay(500);
    Serial.print(".");
  }
  wifiOK = (WiFi.status() == WL_CONNECTED);
  Serial.println(wifiOK ? "\n✓ WiFi OK" : "\n✗ WiFi FAIL");
  Serial.println("\n=== READY ===\n");
}

void loop() {
  float dist = getDistance();
  
  // Debug: Print current state every 5 seconds
  static unsigned long lastStateReport = 0;
  if (millis() - lastStateReport > 5000) {
    Serial.print("Current State: ");
    if (state == IDLE) Serial.println("IDLE - Waiting for QR scan in app");
    else if (state == WAITING_HAND) Serial.println("WAITING_HAND - Hold hand within 5cm");
    else if (state == LID_OPEN) Serial.println("LID_OPEN - Lid is open");
    Serial.print("Distance: ");
    Serial.print(dist);
    Serial.println(" cm");
    lastStateReport = millis();
  }
  
  // STATE: IDLE - Check for QR scan in Firebase
  if (state == IDLE && wifiOK) {
      http.begin(FIREBASE_URL + "lidCommand.json");
      int but httpCode = http.GET();
    
      if (httpCode == 200) {
        String payload = http.getString();
      
        // Debug: Show what we're reading (every 10 polls to avoid spam)
        static int pollCount = 0;
        pollCount++;
        if (pollCount % 10 == 0) {
          Serial.print("Firebase poll result: ");
          Serial.println(payload);
        }
      
        payload.replace("\"", "");
        if (payload.indexOf("OPEN:") >= 0) {
        userId = payload.substring(payload.indexOf(":") + 1);
        Serial.println("\n✅ QR SCANNED! User: " + userId);
        Serial.println("👋 Hold your hand near sensor for 2-3 seconds...\n");
        state = WAITING_HAND;
        
        // Clear command
        http.begin(FIREBASE_URL + "lidCommand.json");
        http.PUT("\"\"");
      }
      } else {
        Serial.print("Firebase GET failed, code: ");
        Serial.println(httpCode);
    }
    http.end();
  }
  
  // STATE: WAITING_HAND - Detect hand hold
  if (state == WAITING_HAND) {
    if (dist > 0 && dist <= handDistance) {
      if (handStart == 0) {
        handStart = millis();
        Serial.println("✋ Hand detected! Keep holding...");
      }
      
      unsigned long holdDuration = millis() - handStart;
      if (holdDuration >= handHoldTime) {
        Serial.println("\n🔓 OPENING LID!\n");
        lidServo.write(90);
        state = LID_OPEN;
        lidStart = millis();
        handStart = 0;
        
        // Update Firebase status
        http.begin(FIREBASE_URL + "status.json");
        http.PUT("{\"isOpen\":true}");
        http.end();
      }
    } else {
      handStart = 0;  // Reset if hand removed
    }
  }
  
  // STATE: LID_OPEN - Monitor for waste & auto-close
  if (state == LID_OPEN) {
    if (dist > 0 && dist <= wasteDistance && !wasteDetected) {
      wasteDetected = true;
      Serial.println("🗑️  WASTE DETECTED!");
    }
    
    if (millis() - lidStart >= lidOpenTime) {
      Serial.println("\n🔒 CLOSING LID");
      lidServo.write(0);
      
      // Log disposal
      if (wasteDetected) {
        Serial.println("✅ Disposal confirmed - User gets points!");
        String log = "{\"binId\":\"bin_002\",\"userId\":\"" + userId + "\",\"timestamp\":" + String(millis()) + ",\"wasteDetected\":true}";
        http.begin(FIREBASE_URL.substring(0, FIREBASE_URL.indexOf("/bins/")) + "/disposal_logs.json");
        http.POST(log);
        http.end();
      }
      
      // Update status
      http.begin(FIREBASE_URL + "status.json");
      http.PUT("{\"isOpen\":false}");
      http.end();
      
      // Reset
      state = IDLE;
      userId = "";
      wasteDetected = false;
      Serial.println("\n=== READY FOR NEXT USER ===\n");
    }
  }
  
  delay(100);
}

float getDistance() {
  digitalWrite(trigPin, LOW);
  delayMicroseconds(2);
  digitalWrite(trigPin, HIGH);
  delayMicroseconds(10);
  digitalWrite(trigPin, LOW);
  
  long duration = pulseIn(echoPin, HIGH, 30000);
  return (duration == 0) ? -1 : duration * 0.034 / 2;
}
