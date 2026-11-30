// =====================================================================
// رحلة آمنة — محاكاة حساسات الحافلة على Wokwi (ESP32)
// يكتب في نفس Firebase اللي يقراه التطبيق (نفس رابط Config.Firebase.baseURL)
//
// كيف يكتشف النظام الطالب بدون ما يمرر بطاقة:
//   - حساسين حركة PIR عند الباب: "خارجي" عند الدرج و"داخلي" داخل الحافلة.
//     خارجي ثم داخلي = ركوب ، داخلي ثم خارجي = نزول.
//   - هوية الطالب: في الواقع قارئ UHF RFID يقرأ بطاقة الطالب من بعيد (من الشنطة) وهو يقرّب من الباب.
//     Wokwi ما فيه قارئ UHF (ولا RC522 يقرأ من بعيد)، فكل زر يمثّل "قارئ UHF قرأ بطاقة هذا الطالب الحين".
//   - حساس وزن HX711 + load cell تحت المقاعد: يكشف لو بقي أحد بعد ما ينهي السائق الرحلة.
//
// المسارات والحقول (مطابقة للتطبيق):
//   POST  /events.json                  { type, studentId, busId, stopId, timestamp }  ← TripEventRecord
//   PATCH /data/students/{id}.json      { status: "onBus" | "atSchool" | "home" }
//   type: boarded | droppedAtSchool | droppedAtHome | childLeftOnBus                 ← TripEventType
// =====================================================================

#include <WiFi.h>                 // الاتصال بالواي فاي
#include <WiFiClientSecure.h>     // اتصال HTTPS (Firebase ما يقبل HTTP عادي)
#include <HTTPClient.h>           // طلبات REST (POST / PATCH)
#include "HX711.h"                // حساس الوزن (مكتبة Bogdan Necula — في libraries.txt)

// ===================== إعدادات الشبكة و Firebase =====================
const char* WIFI_SSID = "Wokwi-GUEST";       // شبكة Wokwi الافتراضية
const char* WIFI_PASSWORD = "";              // مفتوحة بدون باسورد
const int WIFI_CHANNEL = 6;                  // القناة 6 تختصر البحث عن الشبكة (من توثيق Wokwi)
const String FIREBASE_URL = "https://safe-daily-journey-default-rtdb.asia-southeast1.firebasedatabase.app";   // نفس Config في التطبيق

// ===================== بيانات الحافلة والطلاب =====================
const String BUS_ID = "bus_1";               // الحافلة (سائقها الأساسي رمزه 1001 في التطبيق)
const String SCHOOL_STOP_ID = "school_1";    // محطة المدرسة (مدرسة bus_1)
const String UNKNOWN_STUDENT_ID = "unknown"; // لو الوزن كشف أحد بدون ما نعرف هويته

const int STUDENT_COUNT = 3;                 // ٣ طلاب من bus_1 في /data/students

// طالب في الحافلة: معرّفه في Firebase، اسمه للطباعة، بطاقة UHF، محطته، وحالته الحالية
struct Student {
  const char* id;                            // studentId في /data/students
  const char* name;                          // للطباعة في Serial Monitor
  const char* tagId;                         // رقم بطاقة UHF (حقل tagId في Firebase)
  const char* stopId;                        // محطة البيت
  String status;                             // home | onBus | atSchool
};

Student students[STUDENT_COUNT] = {
  { "student_01", "سلمان العبدالله", "TAG-0001", "stop_10", "home" },   // زر ١
  { "student_02", "دانة العبدالله",  "TAG-0002", "stop_01", "home" },   // زر ٢
  { "student_07", "لمى الزهراني",    "TAG-0007", "stop_10", "home" }    // زر ٣
};

// قيم status (نفس النصوص في Firebase)
const String STATUS_HOME = "home";           // في البيت
const String STATUS_ON_BUS = "onBus";        // داخل الحافلة
const String STATUS_AT_SCHOOL = "atSchool";  // في المدرسة

// ===================== الأطراف (مطابقة لـ diagram.json) =====================
const int PIN_PIR_OUTER = 34;                // PIR خارجي (عند الدرج)
const int PIN_PIR_INNER = 35;                // PIR داخلي (داخل الحافلة)
const int PIN_STUDENT_BUTTONS[STUDENT_COUNT] = { 25, 26, 27 };   // أزرار "قراءة UHF" لكل طالب
const int PIN_END_TRIP = 14;                 // زر السائق: إنهاء الرحلة
const int PIN_TRIP_PHASE = 13;               // مفتاح المرحلة: يسار = ذهاب للمدرسة، يمين = عودة للبيت
const int PIN_SCALE_DT = 16;                 // HX711 DT
const int PIN_SCALE_SCK = 4;                 // HX711 SCK
const int PIN_ALARM_LED = 23;                // LED أحمر
const int PIN_BUZZER = 22;                   // بازر

// ===================== قيم ثابتة =====================
const unsigned long PASSAGE_WINDOW_MS = 4000;    // أقصى وقت بين الحساسين عشان نعتبرها مرور واحد
const unsigned long TAG_WINDOW_MS = 8000;        // بطاقة UHF المقروءة تبقى صالحة ٨ ثواني للمرور
const unsigned long BUTTON_DEBOUNCE_MS = 300;    // نتجاهل الضغطات المتكررة خلال هذي المدة
const float SCALE_UNITS_PER_KG = 420.0;          // Wokwi HX711 نوع 50kg: القراءة 0–21000 = 0–50 كجم → 420 لكل كجم
const float OCCUPIED_SEAT_KG = 10.0;             // فوق ١٠ كجم = فيه طفل على المقعد
const unsigned long WEIGHT_READ_INTERVAL_MS = 1000;   // نقرأ الوزن كل ثانية
const int BUZZER_FREQUENCY_HZ = 2000;            // نغمة الإنذار
const unsigned long ALARM_BEEP_MS = 400;         // طول كل نغمة/سكوت في الإنذار
const int HTTP_OK = 200;                         // Firebase يرد 200 عند النجاح

// ===================== الحالة =====================
HX711 scale;                                     // حساس الوزن

int firstSensor = -1;                            // أول حساس انقطع في المرور الحالي (-1 = ما فيه مرور)
unsigned long firstSensorAt = 0;                 // متى انقطع
bool lastOuterState = LOW;                       // آخر قراءة للحساس الخارجي (عشان نلقط لحظة البداية)
bool lastInnerState = LOW;                       // آخر قراءة للحساس الداخلي

int lastTagStudent = -1;                         // آخر طالب قرأ القارئ بطاقته (-1 = ما فيه)
unsigned long lastTagAt = 0;                     // متى انقرأت
// حالة كل زر: هل كان مضغوط في القراءة السابقة؟ ومتى آخر ضغطة؟ — عشان الضغطة الطويلة تنحسب مرة وحدة
struct ButtonState {
  bool wasDown;                                  // مضغوط في اللفة السابقة
  unsigned long lastPressAt;                     // آخر ضغطة محسوبة
};
ButtonState studentButtons[STUDENT_COUNT] = { { false, 0 }, { false, 0 }, { false, 0 } };
ButtonState endTripButton = { false, 0 };

float seatKg = 0;                                // آخر وزن مقروء
unsigned long lastWeightReadAt = 0;              // متى قرأناه
bool alarmActive = false;                        // الإنذار شغّال؟
unsigned long lastAlarmToggleAt = 0;             // آخر تبديل للنغمة
bool alarmToneOn = false;                        // النغمة الحين شغالة ولا ساكتة

// ===================== تعريف الدوال مسبقًا =====================
// Arduino IDE يولّدها تلقائيًا، بس نكتبها صريحة عشان الأنواع الخاصة (ButtonState&) ما تسبب أخطاء
void configurePins();
void setupScale();
void connectToWiFi();
void printHelp();
void readStudentTags();
bool isButtonPressed(int pin, ButtonState& state);
bool hasRecentTag();
void detectDoorPassage();
void onSensorTriggered(int sensorPin);
void expireIncompletePassage();
void handlePassage(bool isBoarding);
void boardStudent(int index);
void dropStudent(int index);
bool isGoingToSchool();
void printTripPhase();
void readSeatWeight();
void checkEndTripButton();
int reportStudentsStillOnBus();
void startAlarm();
void checkAlarmCleared();
bool anyStudentOnBus();
void updateAlarm();
void postEvent(const String& type, const String& studentId, const String& stopId);
void updateStudentStatus(int index, const String& status);
void sendToFirebase(const String& method, const String& path, const String& body, const String& description);

// =====================================================================
void setup() {
  Serial.begin(115200);                          // سرعة Serial Monitor
  configurePins();                               // الأزرار والحساسات والإنذار
  setupScale();                                  // حساس الوزن
  connectToWiFi();                               // Wokwi-GUEST
  Serial.println("✅ النظام جاهز. الحافلة: " + BUS_ID);
  printTripPhase();                              // نطبع المرحلة الحالية (ذهاب/عودة)
  printHelp();                                   // طريقة التجربة
}

void loop() {
  readStudentTags();                             // أزرار UHF
  detectDoorPassage();                           // ترتيب حساسي الباب
  readSeatWeight();                              // الوزن كل ثانية
  checkEndTripButton();                          // زر إنهاء الرحلة
  updateAlarm();                                 // الإنذار (LED + بازر) بدون ما نوقف الحلقة
}

// ===================== التهيئة =====================
void configurePins() {
  pinMode(PIN_PIR_OUTER, INPUT);                 // PIR يعطي HIGH وقت الحركة
  pinMode(PIN_PIR_INNER, INPUT);
  for (int i = 0; i < STUDENT_COUNT; i++) {
    pinMode(PIN_STUDENT_BUTTONS[i], INPUT_PULLUP);   // الزر يوصل للأرضي: مضغوط = LOW
  }
  pinMode(PIN_END_TRIP, INPUT_PULLUP);           // زر الإنهاء
  pinMode(PIN_TRIP_PHASE, INPUT_PULLUP);         // المفتاح يسار يوصل للأرضي (LOW = ذهاب)، يمين يتركه HIGH (عودة)
  pinMode(PIN_ALARM_LED, OUTPUT);                // LED
  pinMode(PIN_BUZZER, OUTPUT);                   // بازر
  digitalWrite(PIN_ALARM_LED, LOW);              // مطفي في البداية
}

void setupScale() {
  scale.begin(PIN_SCALE_DT, PIN_SCALE_SCK);      // توصيل HX711
  scale.set_scale(SCALE_UNITS_PER_KG);           // نحوّل القراءة لكيلوجرام
  scale.tare();                                  // المقاعد فاضية وقت التشغيل = صفر
  Serial.println("⚖️ حساس الوزن جاهز (المقاعد فاضية)");
}

void connectToWiFi() {
  Serial.print("📶 جاري الاتصال بالواي فاي " + String(WIFI_SSID));
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD, WIFI_CHANNEL);   // شبكة مفتوحة
  while (WiFi.status() != WL_CONNECTED) {        // ننتظر لين يتصل
    delay(250);
    Serial.print(".");
  }
  Serial.println(" ✅ متصل");
}

void printHelp() {
  Serial.println("— للتجربة: اضغط زر الطالب (قراءة UHF) ثم حرّك PIR الخارجي ثم الداخلي = ركوب");
  Serial.println("— والعكس (الداخلي ثم الخارجي) = نزول. زر «إنهاء الرحلة» يفحص لو بقي أحد.");
}

// ===================== هوية الطالب (UHF) =====================
// كل زر = قارئ UHF قرأ بطاقة هذا الطالب وهو يقرّب من الباب
void readStudentTags() {
  for (int i = 0; i < STUDENT_COUNT; i++) {
    if (!isButtonPressed(PIN_STUDENT_BUTTONS[i], studentButtons[i])) continue;   // ما فيه ضغطة جديدة
    lastTagStudent = i;                          // نحفظ مين قرّب من الباب
    lastTagAt = millis();                        // ومتى
    Serial.println("📡 قارئ UHF قرأ بطاقة " + String(students[i].tagId) + " ← " + students[i].name);
  }
}

// يرجع true مرة وحدة لحظة الضغط (لو السائق ثبّت إصبعه ما يتكرر)، مع تجاهل الارتداد
bool isButtonPressed(int pin, ButtonState& state) {
  bool isDown = digitalRead(pin) == LOW;         // INPUT_PULLUP: مضغوط = LOW
  bool justPressed = isDown && !state.wasDown;   // انتقل من مرفوع إلى مضغوط
  state.wasDown = isDown;
  if (!justPressed || millis() - state.lastPressAt < BUTTON_DEBOUNCE_MS) return false;
  state.lastPressAt = millis();
  return true;
}

// البطاقة المقروءة لسا صالحة؟
bool hasRecentTag() {
  return lastTagStudent >= 0 && millis() - lastTagAt <= TAG_WINDOW_MS;
}

// ===================== اتجاه المرور (حساسين الباب) =====================
void detectDoorPassage() {
  bool outer = digitalRead(PIN_PIR_OUTER);       // الحساس الخارجي الحين
  bool inner = digitalRead(PIN_PIR_INNER);       // الحساس الداخلي الحين
  if (outer == HIGH && lastOuterState == LOW) onSensorTriggered(PIN_PIR_OUTER);   // بداية حركة خارجية
  if (inner == HIGH && lastInnerState == LOW) onSensorTriggered(PIN_PIR_INNER);   // بداية حركة داخلية
  lastOuterState = outer;
  lastInnerState = inner;
  expireIncompletePassage();                     // لو انتظرنا كثير بدون الحساس الثاني
}

// حساس اشتغل: لو هو الأول نحفظه، ولو الثاني نحدد الاتجاه
void onSensorTriggered(int sensorPin) {
  if (firstSensor == -1 || firstSensor == sensorPin) {   // أول حساس (أو نفس الحساس مرة ثانية)
    firstSensor = sensorPin;
    firstSensorAt = millis();
    Serial.println(sensorPin == PIN_PIR_OUTER ? "🚶 حركة عند الدرج (الحساس الخارجي)" : "🚶 حركة داخل الحافلة (الحساس الداخلي)");
    return;
  }
  bool isBoarding = firstSensor == PIN_PIR_OUTER;  // خارجي ثم داخلي = ركوب
  firstSensor = -1;                                // المرور اكتمل
  handlePassage(isBoarding);
}

void expireIncompletePassage() {
  if (firstSensor == -1 || millis() - firstSensorAt <= PASSAGE_WINDOW_MS) return;
  Serial.println("⏱️ مرور غير مكتمل (اشتغل حساس واحد بس) — تجاهلناه");
  firstSensor = -1;
}

// مرور مكتمل: نربطه بآخر بطاقة UHF مقروءة
void handlePassage(bool isBoarding) {
  Serial.println(isBoarding ? "➡️ اتجاه المرور: ركوب" : "⬅️ اتجاه المرور: نزول");
  if (!hasRecentTag()) {
    Serial.println("⚠️ مرّ شخص بدون بطاقة UHF مقروءة — اضغط زر الطالب قبل ما يمر");
    return;
  }
  int index = lastTagStudent;
  lastTagStudent = -1;                           // البطاقة استُخدمت لهذا المرور
  isBoarding ? boardStudent(index) : dropStudent(index);
}

// ===================== الركوب والنزول =====================
void boardStudent(int index) {
  Student& student = students[index];
  if (student.status == STATUS_ON_BUS) {         // راكب أصلًا
    Serial.println("ℹ️ " + String(student.name) + " داخل الحافلة أصلًا");
    return;
  }
  String stopId = isGoingToSchool() ? student.stopId : SCHOOL_STOP_ID;   // الذهاب: من البيت، العودة: من المدرسة
  Serial.println("🟢 ركب " + String(student.name));
  updateStudentStatus(index, STATUS_ON_BUS);
  postEvent("boarded", student.id, stopId);
  checkAlarmCleared();
}

void dropStudent(int index) {
  Student& student = students[index];
  if (student.status != STATUS_ON_BUS) {         // مو راكب أصلًا
    Serial.println("ℹ️ " + String(student.name) + " مو داخل الحافلة");
    return;
  }
  bool toSchool = isGoingToSchool();
  Serial.println(toSchool ? "🏫 نزل " + String(student.name) + " عند المدرسة" : "🏠 نزل " + String(student.name) + " عند البيت");
  updateStudentStatus(index, toSchool ? STATUS_AT_SCHOOL : STATUS_HOME);
  postEvent(toSchool ? "droppedAtSchool" : "droppedAtHome", student.id, toSchool ? SCHOOL_STOP_ID : student.stopId);
  checkAlarmCleared();                           // لو كان هو الطفل المنسي، الإنذار يقف
}

// المفتاح يسار (LOW) = ذهاب للمدرسة، يمين (HIGH) = عودة للبيت
bool isGoingToSchool() {
  return digitalRead(PIN_TRIP_PHASE) == LOW;
}

void printTripPhase() {
  Serial.println(isGoingToSchool() ? "🧭 المرحلة: ذهاب للمدرسة (النزول = droppedAtSchool)"
                                   : "🧭 المرحلة: عودة للبيت (النزول = droppedAtHome)");
}

// ===================== الوزن وإنهاء الرحلة =====================
void readSeatWeight() {
  if (millis() - lastWeightReadAt < WEIGHT_READ_INTERVAL_MS) return;   // كل ثانية بس
  lastWeightReadAt = millis();
  float kg = scale.get_units(1);                 // قراءة وحدة بالكيلو
  if (abs(kg - seatKg) >= 1.0) {                 // نطبع بس لو تغيّر كيلو أو أكثر
    Serial.println("⚖️ الوزن على المقاعد: " + String(kg, 1) + " كجم");
  }
  seatKg = kg;
  if (alarmActive) checkAlarmCleared();          // لو انشال الوزن والإنذار شغال
}

void checkEndTripButton() {
  if (!isButtonPressed(PIN_END_TRIP, endTripButton)) return;
  Serial.println("🛑 السائق أنهى الرحلة — نفحص الحافلة...");
  printTripPhase();
  int leftCount = reportStudentsStillOnBus();    // طلاب حالتهم onBus
  if (leftCount == 0 && seatKg >= OCCUPIED_SEAT_KG) {   // ما فيه طالب معروف بس فيه وزن
    Serial.println("🚨 فيه وزن " + String(seatKg, 1) + " كجم على المقاعد بدون طالب معروف!");
    postEvent("childLeftOnBus", UNKNOWN_STUDENT_ID, "");
    leftCount++;
  }
  if (leftCount > 0) {
    startAlarm();
  } else {
    Serial.println("✅ الحافلة فاضية — ما فيه أحد منسي");
  }
}

// يرسل childLeftOnBus لكل طالب حالته onBus، ويرجع عددهم
int reportStudentsStillOnBus() {
  int count = 0;
  for (int i = 0; i < STUDENT_COUNT; i++) {
    if (students[i].status != STATUS_ON_BUS) continue;
    Serial.println("🚨 " + String(students[i].name) + " ما زال داخل الحافلة!");
    postEvent("childLeftOnBus", students[i].id, students[i].stopId);
    count++;
  }
  return count;
}

// ===================== الإنذار (LED أحمر + بازر) =====================
void startAlarm() {
  alarmActive = true;
  digitalWrite(PIN_ALARM_LED, HIGH);             // LED أحمر
  Serial.println("🔴 الإنذار شغّال — يوقف لما ينزل الطفل (زره ثم الداخلي ثم الخارجي) ويرجع الوزن تحت " + String(OCCUPIED_SEAT_KG, 0) + " كجم");
}

// الإنذار يوقف لما ما يبقى طالب onBus والوزن تحت الحد
void checkAlarmCleared() {
  if (!alarmActive || anyStudentOnBus() || seatKg >= OCCUPIED_SEAT_KG) return;
  alarmActive = false;
  digitalWrite(PIN_ALARM_LED, LOW);
  noTone(PIN_BUZZER);
  Serial.println("🟢 الإنذار وقف — الحافلة فاضية");
}

bool anyStudentOnBus() {
  for (int i = 0; i < STUDENT_COUNT; i++) {
    if (students[i].status == STATUS_ON_BUS) return true;
  }
  return false;
}

// نغمة متقطعة بدون delay عشان الحساسات تكمل شغلها
void updateAlarm() {
  if (!alarmActive || millis() - lastAlarmToggleAt < ALARM_BEEP_MS) return;
  lastAlarmToggleAt = millis();
  alarmToneOn = !alarmToneOn;
  alarmToneOn ? tone(PIN_BUZZER, BUZZER_FREQUENCY_HZ) : noTone(PIN_BUZZER);
}

// ===================== Firebase (REST عبر HTTPS) =====================
// POST /events.json — نفس الحقول اللي يقراها التطبيق (TripEventRecord)
void postEvent(const String& type, const String& studentId, const String& stopId) {
  String body = "{";
  body += "\"type\":\"" + type + "\",";                  // نوع الحدث
  body += "\"studentId\":\"" + studentId + "\",";        // الطالب
  body += "\"busId\":\"" + BUS_ID + "\",";               // الحافلة (السائق يفلتر عليها)
  body += "\"stopId\":\"" + stopId + "\",";              // المحطة
  body += "\"timestamp\":{\".sv\":\"timestamp\"}";       // وقت خادم Firebase بالملي ثانية
  body += "}";
  sendToFirebase("POST", "/events.json", body, "حدث " + type);
}

// PATCH /data/students/{id}.json — نعدّل status بس ونخلي باقي الحقول
void updateStudentStatus(int index, const String& status) {
  students[index].status = status;               // الحالة عندنا
  String path = "/data/students/" + String(students[index].id) + ".json";
  sendToFirebase("PATCH", path, "{\"status\":\"" + status + "\"}", "حالة " + String(students[index].name) + " = " + status);
}

// طلب واحد لـ Firebase مع طباعة النتيجة
void sendToFirebase(const String& method, const String& path, const String& body, const String& description) {
  if (WiFi.status() != WL_CONNECTED) {           // انقطع الواي فاي
    Serial.println("❌ ما فيه اتصال — ما انرسل: " + description);
    return;
  }
  WiFiClientSecure client;                       // اتصال مشفّر
  client.setInsecure();                          // للمحاكاة: بدون التحقق من شهادة الخادم (في المنتج الحقيقي نضيف شهادة Google)
  HTTPClient http;
  http.begin(client, FIREBASE_URL + path);       // الرابط الكامل
  http.addHeader("Content-Type", "application/json");
  int code = http.sendRequest(method.c_str(), body);   // POST أو PATCH
  if (code == HTTP_OK) {
    Serial.println("☁️ انرسل لـ Firebase: " + description);
  } else {
    Serial.println("❌ Firebase رد بـ " + String(code) + " (" + description + "): " + http.getString());
  }
  http.end();                                    // نقفل الاتصال
}
