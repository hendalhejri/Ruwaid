// رحلة آمنة: كود ESP32
// يقرأ بطاقة الطالب (RC522) ومجس الوزن (HX711) والموقع (GPS NEO-6M)
// ويرسل حالة الرحلة إلى Firebase Realtime Database، والتطبيق يقرأها من هناك
//
// المكتبات المطلوبة (من Arduino IDE: Tools > Manage Libraries):
//   MFRC522      by GithubCommunity
//   HX711        by Bogdan Necula
//   TinyGPSPlus  by Mikal Hart
//
// التوصيل:
//   RC522:  SDA -> 5   SCK -> 18   MOSI -> 23   MISO -> 19   RST -> 22   3.3V -> 3.3V   GND -> GND
//   HX711:  DT  -> 32  SCK -> 33   VCC -> 3.3V  GND -> GND
//   GPS:    TX  -> 16  RX  -> 17   VCC -> 3.3V (أو 5V حسب الوحدة)  GND -> GND

#include <WiFi.h>
#include <WiFiClientSecure.h>
#include <HTTPClient.h>
#include <SPI.h>
#include <MFRC522.h>
#include <HX711.h>
#include <TinyGPSPlus.h>
#include <time.h>

// ===== الإعدادات: عدّليها =====
const char* WIFI_NAME = "WIFI_NAME";
const char* WIFI_PASSWORD = "WIFI_PASSWORD";
const String FIREBASE_URL = "https://YOUR-PROJECT-default-rtdb.firebaseio.com";

// رقم بطاقة الطالب: شغّلي الكود ومرّري البطاقة، وانسخي الرقم من Serial Monitor
// إذا تركتيه فاضي، أي بطاقة تُقبل
const String STUDENT_CARD = "";

const float SEATED_KG = 10.0;          // فوق هذا الوزن يعتبر الطالب جالس
float CALIBRATION_FACTOR = 21000.0;    // يتعاير بالتجربة بوزن معروف
const unsigned long SEAT_ALERT_MS = 2UL * 60 * 1000;   // تنبيه إذا ما تأكد الجلوس خلال دقيقتين
const unsigned long LEFT_ON_SEAT_MS = 30UL * 1000;     // تنبيه إذا بقي وزن على المقعد ٣٠ ثانية بعد النزول

// ===== الأطراف =====
#define RFID_SS 5
#define RFID_RST 22
#define SCALE_DT 32
#define SCALE_SCK 33
#define GPS_RX 16
#define GPS_TX 17

MFRC522 rfid(RFID_SS, RFID_RST);
HX711 scale;
TinyGPSPlus gps;
HardwareSerial gpsSerial(2);

// حالة الرحلة
bool boarded = false;
bool seated = false;
bool arrived = false;
bool seatAlertSent = false;
bool leftAlertSent = false;
unsigned long boardedAt = 0;
unsigned long arrivedAt = 0;
unsigned long lastWeightRead = 0;
unsigned long lastGpsSend = 0;
float currentKg = 0;

// الوقت الحالي بالعربي، مثل "٦:٤٢ ص"
String timeNow() {
  struct tm t;
  if (!getLocalTime(&t)) return "";
  int hour = t.tm_hour % 12;
  if (hour == 0) hour = 12;
  char raw[8];
  snprintf(raw, sizeof(raw), "%d:%02d", hour, t.tm_min);

  const char* digits[] = {"٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"};
  String result = "";
  for (int i = 0; raw[i]; i++) {
    if (raw[i] >= '0' && raw[i] <= '9') result += digits[raw[i] - '0'];
    else result += raw[i];
  }
  return result + (t.tm_hour < 12 ? " ص" : " م");
}

// يحدّث جزء من بيانات الرحلة في Firebase
void sendToFirebase(const String& json) {
  if (WiFi.status() != WL_CONNECTED) return;
  WiFiClientSecure client;
  client.setInsecure();
  HTTPClient http;
  http.begin(client, FIREBASE_URL + "/trip.json");
  http.addHeader("Content-Type", "application/json");
  int code = http.sendRequest("PATCH", json);
  Serial.printf("Firebase %d: %s\n", code, json.c_str());
  http.end();
}

void setup() {
  Serial.begin(115200);

  WiFi.begin(WIFI_NAME, WIFI_PASSWORD);
  Serial.print("Connecting to WiFi");
  while (WiFi.status() != WL_CONNECTED) {
    delay(500);
    Serial.print(".");
  }
  Serial.println(" connected");

  // توقيت السعودية (+3)
  configTime(3 * 3600, 0, "pool.ntp.org");

  SPI.begin();
  rfid.PCD_Init();

  scale.begin(SCALE_DT, SCALE_SCK);
  scale.set_scale(CALIBRATION_FACTOR);
  scale.tare();  // المقعد لازم يكون فاضي وقت التشغيل

  gpsSerial.begin(9600, SERIAL_8N1, GPS_RX, GPS_TX);

  // بداية رحلة جديدة
  sendToFirebase("{\"boarded\":false,\"seated\":false,\"arrived\":false,"
                 "\"boardedAt\":null,\"seatedAt\":null,\"arrivedAt\":null,\"alert\":null,\"absent\":null}");
  Serial.println("Ready. Scan the student card.");
}

void loop() {
  checkCard();
  checkWeight();
  checkGps();
  checkAlerts();
}

// البطاقة: أول تمريرة ركوب، والثانية نزول
void checkCard() {
  if (!rfid.PICC_IsNewCardPresent() || !rfid.PICC_ReadCardSerial()) return;

  String uid = "";
  for (byte i = 0; i < rfid.uid.size; i++) {
    if (rfid.uid.uidByte[i] < 0x10) uid += "0";
    uid += String(rfid.uid.uidByte[i], HEX);
  }
  uid.toUpperCase();
  rfid.PICC_HaltA();
  Serial.println("Card: " + uid);

  if (STUDENT_CARD != "" && uid != STUDENT_CARD) {
    Serial.println("Unknown card");
    return;
  }

  if (!boarded) {
    boarded = true;
    arrived = false;
    seatAlertSent = false;
    leftAlertSent = false;
    boardedAt = millis();
    sendToFirebase("{\"boarded\":true,\"boardedAt\":\"" + timeNow() + "\",\"arrived\":false,\"arrivedAt\":null,\"alert\":null}");
  } else {
    boarded = false;
    seated = false;
    arrived = true;
    arrivedAt = millis();
    sendToFirebase("{\"boarded\":false,\"seated\":false,\"arrived\":true,\"arrivedAt\":\"" + timeNow() + "\"}");
  }
  delay(1500);  // عشان ما تنقرأ البطاقة مرتين
}

// الوزن: يتأكد إن الطالب جالس فعلاً بعد ما ركب
void checkWeight() {
  if (millis() - lastWeightRead < 500) return;
  lastWeightRead = millis();

  currentKg = scale.get_units(5);
  bool nowSeated = boarded && currentKg >= SEATED_KG;

  if (nowSeated != seated) {
    seated = nowSeated;
    if (seated) {
      sendToFirebase("{\"seated\":true,\"seatedAt\":\"" + timeNow() + "\",\"weightKg\":" + String(currentKg, 1) + ",\"alert\":null}");
    } else {
      sendToFirebase("{\"seated\":false,\"weightKg\":" + String(currentKg, 1) + "}");
    }
  }
}

// الموقع: يرسل كل ١٠ ثواني
void checkGps() {
  while (gpsSerial.available()) gps.encode(gpsSerial.read());

  if (millis() - lastGpsSend < 10000) return;
  lastGpsSend = millis();

  if (gps.location.isValid()) {
    sendToFirebase("{\"lat\":" + String(gps.location.lat(), 6) + ",\"lng\":" + String(gps.location.lng(), 6) + "}");
  } else {
    Serial.println("GPS: waiting for signal (needs open sky)");
  }
}

// التنبيهات
void checkAlerts() {
  // ركب ولم يتأكد جلوسه خلال دقيقتين
  if (boarded && !seated && !seatAlertSent && millis() - boardedAt > SEAT_ALERT_MS) {
    seatAlertSent = true;
    sendToFirebase("{\"alert\":\"seat_not_confirmed\"}");
  }
  // نزل بالبطاقة لكن ما زال فيه وزن على المقعد
  if (arrived && !leftAlertSent && currentKg >= SEATED_KG && millis() - arrivedAt > LEFT_ON_SEAT_MS) {
    leftAlertSent = true;
    sendToFirebase("{\"alert\":\"seat_occupied_after_trip\"}");
  }
}
