// =====================================================================
// رحلة آمنة — محاكاة نقاط التفتيش على Wokwi (ESP32)
// يكتب في نفس Firebase اللي يقراه التطبيق (نفس رابط Config.Firebase.baseURL)
//
// الفكرة: نقطتين تفتيش — باب الباص (busDoor) وبوابة المدرسة (schoolGate). الطالب يمر بدون ما يسوي شي.
//   - كل نقطة فيها هوائيين UHF: خارجي وداخلي. البطاقة انقرت من الخارجي ثم الداخلي خلال ٤ ثواني = in، والعكس = out.
//   - Wokwi ما فيه قارئ UHF: كل زر طالب يمثّل "البطاقة دخلت مدى القارئ"، وحساسي الحركة PIR يمثّلون الهوائيين.
//     كل طالب بطاقته في المدى ينحسب لحاله، فلو مر طالبين مع بعض كل واحد ينحسب صح.
//   - المفتاح المنزلق يختار النقطة: يسار = باب الباص، يمين = بوابة المدرسة.
//   - مكان الطالب: home → onBus → offBus → atSchool → offSchool → onBus → home (نفس StudentLocationResolver في التطبيق).
//     عند التشغيل يقرأ حالة كل طالب من /data/students/{id} (status + statusDay) ويخزنها، ويحدّثها بعد كل كتابة ناجحة.
//     ما فيه قراءة وقت المرور (عشان الحساسات ما تنتظر الشبكة)، فلو حرّكتي طالب من التطبيق وWokwi شغّال أعيدي تشغيله.
//     لو انعادت المحاكاة؛ وحالة يوم قديم = البيت (نفس قاعدة التطبيق: كل يوم يبدأ من البيت).
//     مرور ما يناسب مكانه → ما تتغير حالته وينكتب حدث anomaly للسائق والمدرسة.
//   - حساس وزن HX711 واحد = مجموع وزن المقاعد (ما فيه مقعد مخصص لأحد).
//   - زر "إنهاء الرحلة": طالب حالته onBus أو وزن فوق الحد → childLeftOnBus للسائق + LED أحمر وبازر.
//     التصعيد بعد المهلة يحسبه التطبيق (ما عندنا خادم).
//   - موثوقية الإرسال: أي فشل (مثل -1 اتصال مؤقت) يعيد المحاولة لحد ٣ مرات. ولو فشلت كل المحاولات
//     لتسجيل مرور عند نقطة تفتيش، حالة الطالب المحلية ما تتغير أبدًا (عشان ما يختلف عن /checkpoints
//     اللي ما انكتب فيها المرور أصلًا)، وبس يطبع تحذير بدل ما يفترض إنه نجح.
//
// المسارات والحقول (مطابقة للتطبيق):
//   POST  /checkpoints.json          { studentId, checkpoint, direction, busId, schoolId, timestamp }  ← CheckpointPass
//   POST  /events.json               { type: anomaly | childLeftOnBus, studentId, busId, checkpoint?, timestamp }  ← TripEventRecord
//   GET   /data/students/{id}.json   عند التشغيل بس: status, statusDay
//   PATCH /data/students/{id}.json   { status: home | onBus | offBus | atSchool | offSchool | onBusReturn, statusDay }
//   PATCH /busState/bus_1.json       { seatWeightKg }                                                    ← BusState
// =====================================================================

#include <WiFi.h>                 // الاتصال بالواي فاي
#include <WiFiClientSecure.h>     // اتصال HTTPS (Firebase ما يقبل HTTP عادي)
#include <HTTPClient.h>           // طلبات REST
#include "HX711.h"                // حساس الوزن (مكتبة Bogdan Necula — في libraries.txt)
#include <time.h>                 // تاريخ اليوم من خادم NTP (لمقارنة statusDay)

// ===================== إعدادات الشبكة و Firebase =====================
const char* WIFI_SSID = "Wokwi-GUEST";       // شبكة Wokwi الافتراضية
const char* WIFI_PASSWORD = "";              // مفتوحة بدون باسورد
const int WIFI_CHANNEL = 6;                  // القناة 6 تختصر البحث عن الشبكة (من توثيق Wokwi)
const char* NTP_SERVER = "pool.ntp.org";     // خادم الوقت
const long UTC_OFFSET_SECONDS = 3 * 3600;    // توقيت السعودية (+3) — نفس يوم الجوال
const unsigned long NTP_WAIT_MS = 5000;      // أقصى انتظار لوقت NTP
const String FIREBASE_URL = "https://safe-daily-journey-default-rtdb.asia-southeast1.firebasedatabase.app";   // نفس Config في التطبيق

// ===================== بيانات الحافلة والطلاب =====================
const String BUS_ID = "bus_1";               // الحافلة (سائقها الأساسي رمزه 1001 في التطبيق)
const String SCHOOL_ID = "school_1";         // مدرسة طلاب bus_1
const String UNKNOWN_STUDENT_ID = "unknown"; // الوزن كشف أحد بدون ما نعرف هويته (نفس CheckpointAlertPolicy.unknownStudentId)

const int STUDENT_COUNT = 3;                 // ٣ طلاب من bus_1 في /data/students

// أماكن الطالب (نفس StudentLocation في التطبيق، والذهاب والعودة داخل الباص منفصلين)
enum Location { HOME, ON_BUS, OFF_BUS, AT_SCHOOL, OFF_SCHOOL, ON_BUS_RETURN };   // نفس StudentLocation في التطبيق

// ⚠️ جدول الانتقالات الوحيد — لازم يطابق StudentLocationResolver.transitions في التطبيق حرفيًا
// (لو عدّلتي هنا عدّلي هناك؛ اختبار CheckpointLogicTests.testTransitionTableCoversEveryCell يمر على كل خانة)
// ذهاب:  home → (busDoor in) onBus → (busDoor out) offBus → (schoolGate in) atSchool
// عودة:  atSchool → (schoolGate out) offSchool → (busDoor in) onBusReturn → (busDoor out) home
// أي مرور غير هذا = anomaly والحالة ما تتغير (مثلًا offBus + busDoor in: لازم يدخل المدرسة أول)
struct Transition {
  Location from;                             // المكان قبل
  bool atSchoolGate;                         // true = بوابة المدرسة، false = باب الباص
  bool goingIn;                              // true = in ، false = out
  Location to;                               // المكان بعد
};
const Transition TRANSITIONS[] = {
  { HOME,          false, true,  ON_BUS },          // ذهاب: ركب من البيت
  { ON_BUS,        false, false, OFF_BUS },         // ذهاب: نزل عند المدرسة
  { OFF_BUS,       true,  true,  AT_SCHOOL },       // ذهاب: دخل المدرسة
  { AT_SCHOOL,     true,  false, OFF_SCHOOL },      // عودة: طلع من المدرسة
  { OFF_SCHOOL,    false, true,  ON_BUS_RETURN },   // عودة: ركب للعودة
  { ON_BUS_RETURN, false, false, HOME }             // عودة: وصل البيت
};
const int TRANSITION_COUNT = sizeof(TRANSITIONS) / sizeof(TRANSITIONS[0]);

// الأزرار تمثّل بطاقة كل طالب، لأن Wokwi ما فيه قارئ UHF؛ والهوائيين (حساسي PIR) يمثّلون القارئ عند النقطة.
// يعني: الضغط على "بطاقة سلمان" = بطاقة سلمان صارت قريبة من القارئ، والهوائي اللي يقرأ أول يحدد الاتجاه.

// طالب: معرّفه، اسمه، بطاقته، مكانه، وحالة قراءة الهوائيين له
struct Student {
  const char* id;                            // studentId في /data/students
  const char* name;                          // للطباعة
  const char* tagId;                         // رقم بطاقة UHF (حقل tagId في Firebase)
  Location location;                         // مكانه الحالي (يتزامن من Firebase عند التشغيل)
  bool tagInRange;                           // بطاقته في مدى القارئ الحين؟ (زره انضغط)
  unsigned long tagSeenAt;                   // متى دخلت المدى
  int pendingAntenna;                        // أول هوائي قرأها في المرور الحالي (-1 = ما فيه)
  unsigned long pendingAt;                   // متى
  bool reminded;                             // طبعنا تذكير "باقي ٣ ثواني" لهذا المرور؟
};

Student students[STUDENT_COUNT] = {
  { "student_01", "سلمان العبدالله", "TAG-0001", HOME, false, 0, -1, 0, false },   // زر ١ (ابن parent_01)
  { "student_02", "دانة العبدالله",  "TAG-0002", HOME, false, 0, -1, 0, false },   // زر ٢ (بنت parent_01)
  { "student_07", "لمى الزهراني",    "TAG-0007", HOME, false, 0, -1, 0, false }    // زر ٣ (ولي أمر ثاني)
};

// ===================== الأطراف (مطابقة لـ diagram.json) =====================
const int PIN_ANTENNA_OUTER = 34;            // الهوائي الخارجي (antennaOuter في diagram.json — PIR يسار)
const int PIN_ANTENNA_INNER = 35;            // الهوائي الداخلي (antennaInner — PIR يمين)
const int PIN_STUDENT_BUTTONS[STUDENT_COUNT] = { 25, 26, 27 };   // "بطاقة الطالب دخلت مدى القارئ"
const int PIN_END_TRIP = 14;                 // زر السائق: إنهاء الرحلة
const int PIN_CHECKPOINT = 13;               // swCheckpoint: يسار = باب الباص، يمين = بوابة المدرسة
const int PIN_SCALE_DT = 16;                 // HX711 DT
const int PIN_SCALE_SCK = 4;                 // HX711 SCK
const int PIN_ALARM_LED = 23;                // LED أحمر
const int PIN_BUZZER = 22;                   // بازر

const int ANTENNA_OUTER = 0;                 // رقم الهوائي الخارجي في pendingAntenna
const int ANTENNA_INNER = 1;                 // رقم الهوائي الداخلي

// ===================== قيم ثابتة (نفس Config في التطبيق) =====================
const unsigned long DIRECTION_WINDOW_MS = 10000; // في المحاكاة: ١٠ ثواني بين الهوائيين (الضغط على PIR ثم Simulate Motion ياخذ وقت)
                                                 // القارئ الحقيقي أسرع، والتطبيق يستخدم ٤ ثواني (Config.Checkpoints.directionWindow)
const unsigned long TAG_RANGE_MS = 20000;        // في المحاكاة: البطاقة تبقى في المدى ٢٠ ثانية بعد ضغط زرها
const unsigned long COUNTDOWN_REMINDER_MS = 3000; // تذكير لما يبقى ٣ ثواني على نهاية النافذة
const unsigned long BUTTON_DEBOUNCE_MS = 300;    // نتجاهل الارتداد
const float SCALE_UNITS_PER_KG = 420.0;          // Wokwi HX711 نوع 50kg: 0–21000 = 0–50 كجم → 420 لكل كجم
const float OCCUPIED_SEAT_KG = 10.0;             // فوق ١٠ كجم = فيه أحد (Config.Seats.occupiedThresholdKg)
const float WEIGHT_REPORT_STEP_KG = 1.0;         // نكتب الوزن لـ Firebase لو تغيّر كيلو أو أكثر
const unsigned long WEIGHT_READ_INTERVAL_MS = 1000;   // نقرأ الوزن كل ثانية
const int BUZZER_FREQUENCY_HZ = 2000;            // نغمة الإنذار
const unsigned long ALARM_BEEP_MS = 400;         // طول كل نغمة/سكوت
const int HTTP_OK = 200;                         // Firebase يرد 200 عند النجاح
const int HTTP_MAX_ATTEMPTS = 3;                 // عدد محاولات الإرسال قبل ما نعتبره فشل نهائي
const unsigned long HTTP_RETRY_DELAY_MS = 300;   // انتظار قصير بين المحاولات

// ===================== الحالة =====================
HX711 scale;                                     // حساس الوزن

// حالة زر: كان مضغوط في اللفة السابقة؟ ومتى آخر ضغطة؟ — عشان الضغطة الطويلة تنحسب مرة وحدة
struct ButtonState {
  bool wasDown;
  unsigned long lastPressAt;
};
ButtonState studentButtons[STUDENT_COUNT] = { { false, 0 }, { false, 0 }, { false, 0 } };
ButtonState endTripButton = { false, 0 };

bool lastOuterState = LOW;                       // آخر قراءة للهوائي الخارجي (نلقط لحظة البداية)
bool lastInnerState = LOW;                       // آخر قراءة للهوائي الداخلي
bool lastCheckpointIsGate = false;               // آخر وضع للمفتاح (نطبع لما يتغير)

float seatKg = 0;                                // آخر وزن مقروء
float reportedSeatKg = -100;                     // آخر وزن انكتب في Firebase
unsigned long lastWeightReadAt = 0;
bool alarmActive = false;                        // الإنذار شغّال؟
unsigned long lastAlarmToggleAt = 0;
bool alarmToneOn = false;

// ===================== تعريف الدوال مسبقًا =====================
// Arduino IDE يولّدها تلقائيًا، بس نكتبها صريحة عشان الأنواع الخاصة ما تسبب أخطاء
void configurePins();
void setupScale();
void connectToWiFi();
void printHelp();
bool isButtonPressed(int pin, ButtonState& state);
void readStudentTags();
void expireTags();
void readAntennas();
void onAntennaRead(int antenna);
void completePass(int index, const String& direction);
bool isSchoolGate();
String checkpointName();
void watchCheckpointSwitch();
bool nextLocation(Location from, bool atSchoolGate, bool goingIn, Location& to);
String locationValue(Location location);
String locationTitle(Location location);
void readSeatWeight();
void checkEndTripButton();
int reportStudentsStillOnBus();
bool anyStudentOnBus();
void startAlarm();
void checkAlarmCleared();
void updateAlarm();
bool postCheckpoint(int index, const String& direction);
void postEvent(const String& type, const String& studentId, const String& checkpoint);
void updateStudentStatus(int index);
void updateSeatWeight(float kilograms);
bool sendToFirebase(const String& method, const String& path, const String& body, const String& description);
void setupClock();
String todayString();
void syncStudentsFromFirebase();
Location locationFromStatus(const String& status);
void refreshLocationFromFirebase(int index);
String tripTitle(Location location);
String jsonStringField(const String& json, const String& key);
String getFromFirebase(const String& path);

// =====================================================================
void setup() {
  Serial.begin(115200);                          // سرعة Serial Monitor
  configurePins();                               // الأزرار والحساسات والإنذار
  setupScale();                                  // حساس الوزن
  connectToWiFi();                               // Wokwi-GUEST
  setupClock();                                  // تاريخ اليوم (لمقارنة statusDay)
  syncStudentsFromFirebase();                    // حالة كل طالب من Firebase بدل افتراض البيت
  updateSeatWeight(0);                           // المقاعد فاضية في بداية التشغيل
  Serial.println("✅ النظام جاهز. الحافلة: " + BUS_ID);
  lastCheckpointIsGate = isSchoolGate();
  Serial.println("📍 نقطة التفتيش: " + checkpointName());
  printHelp();
}

void loop() {
  watchCheckpointSwitch();                       // باب الباص أو بوابة المدرسة
  readStudentTags();                             // البطاقات اللي دخلت المدى
  expireTags();                                  // البطاقات اللي طلعت من المدى
  readAntennas();                                // ترتيب الهوائيين لكل طالب
  readSeatWeight();                              // الوزن كل ثانية
  checkEndTripButton();                          // زر إنهاء الرحلة
  updateAlarm();                                 // الإنذار بدون ما نوقف الحلقة
}

// ===================== التهيئة =====================
void configurePins() {
  pinMode(PIN_ANTENNA_OUTER, INPUT);             // PIR يعطي HIGH وقت الحركة
  pinMode(PIN_ANTENNA_INNER, INPUT);
  for (int i = 0; i < STUDENT_COUNT; i++) {
    pinMode(PIN_STUDENT_BUTTONS[i], INPUT_PULLUP);   // مضغوط = LOW
  }
  pinMode(PIN_END_TRIP, INPUT_PULLUP);
  pinMode(PIN_CHECKPOINT, INPUT_PULLUP);         // يسار يوصل للأرضي (LOW = باب الباص)، يمين HIGH (بوابة المدرسة)
  pinMode(PIN_ALARM_LED, OUTPUT);
  pinMode(PIN_BUZZER, OUTPUT);
  digitalWrite(PIN_ALARM_LED, LOW);
}

void setupScale() {
  scale.begin(PIN_SCALE_DT, PIN_SCALE_SCK);      // توصيل HX711
  scale.set_scale(SCALE_UNITS_PER_KG);           // القراءة → كيلوجرام
  scale.tare();                                  // المقاعد فاضية وقت التشغيل = صفر
  Serial.println("⚖️ حساس وزن المقاعد جاهز (مجموع، بدون مقعد مخصص)");
}

void connectToWiFi() {
  Serial.print("📶 جاري الاتصال بالواي فاي " + String(WIFI_SSID));
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD, WIFI_CHANNEL);
  while (WiFi.status() != WL_CONNECTED) {
    delay(250);
    Serial.print(".");
  }
  Serial.println(" ✅ متصل");
}

void printHelp() {
  Serial.println("— اضغط زر الطالب (بطاقته دخلت المدى) ثم PIR الخارجي ثم الداخلي = داخل، والعكس = طالع");
  Serial.println("— المفتاح: يسار باب الباص، يمين بوابة المدرسة. زر «إنهاء الرحلة» يفحص لو بقي أحد.");
}

// ===================== الأزرار =====================
// true مرة وحدة لحظة الضغط (لو تثبّت الإصبع ما يتكرر)، مع تجاهل الارتداد
bool isButtonPressed(int pin, ButtonState& state) {
  bool isDown = digitalRead(pin) == LOW;
  bool justPressed = isDown && !state.wasDown;
  state.wasDown = isDown;
  if (!justPressed || millis() - state.lastPressAt < BUTTON_DEBOUNCE_MS) return false;
  state.lastPressAt = millis();
  return true;
}

// ===================== نقطة التفتيش =====================
bool isSchoolGate() {
  return digitalRead(PIN_CHECKPOINT) == HIGH;    // يمين = بوابة المدرسة
}

String checkpointName() {
  return isSchoolGate() ? "بوابة المدرسة (schoolGate)" : "باب الباص (busDoor)";
}

void watchCheckpointSwitch() {
  bool gate = isSchoolGate();
  if (gate == lastCheckpointIsGate) return;
  lastCheckpointIsGate = gate;
  Serial.println("📍 نقطة التفتيش صارت: " + checkpointName());
}

// ===================== بطاقات UHF =====================
// زر الطالب = بطاقته دخلت مدى القارئ (في الواقع القارئ يقراها من الشنطة وهو يقرّب)
void readStudentTags() {
  for (int i = 0; i < STUDENT_COUNT; i++) {
    if (!isButtonPressed(PIN_STUDENT_BUTTONS[i], studentButtons[i])) continue;
    students[i].tagInRange = true;
    students[i].tagSeenAt = millis();
    Serial.println("📡 بطاقة " + String(students[i].tagId) + " في مدى القارئ ← " + students[i].name);
  }
}

// البطاقة تطلع من المدى بعد مدة، وأي مرور ناقص لها ينلغي
void expireTags() {
  for (int i = 0; i < STUDENT_COUNT; i++) {
    Student& student = students[i];
    unsigned long waited = millis() - student.pendingAt;                 // كم مضى من النافذة
    if (student.pendingAntenna != -1 && !student.reminded && waited + COUNTDOWN_REMINDER_MS >= DIRECTION_WINDOW_MS
        && waited <= DIRECTION_WINDOW_MS) {
      student.reminded = true;
      Serial.println("⏳ باقي " + String(COUNTDOWN_REMINDER_MS / 1000) + " ثواني للهوائي الثاني (" + student.name + ")");
    }
    if (student.pendingAntenna != -1 && waited > DIRECTION_WINDOW_MS) {
      Serial.println("⏱️ مرور غير مكتمل لـ " + String(student.name) + " (هوائي واحد بس) — تجاهلناه");
      student.pendingAntenna = -1;
    }
    if (student.tagInRange && millis() - student.tagSeenAt > TAG_RANGE_MS) {
      student.tagInRange = false;                // ما عاد في المدى
    }
  }
}

// ===================== الهوائيين =====================
void readAntennas() {
  bool outer = digitalRead(PIN_ANTENNA_OUTER);
  bool inner = digitalRead(PIN_ANTENNA_INNER);
  if (outer == HIGH && lastOuterState == LOW) onAntennaRead(ANTENNA_OUTER);   // الخارجي قرأ
  if (inner == HIGH && lastInnerState == LOW) onAntennaRead(ANTENNA_INNER);   // الداخلي قرأ
  lastOuterState = outer;
  lastInnerState = inner;
}

// الهوائي قرأ كل البطاقات اللي في المدى — كل طالب ينحسب لحاله
void onAntennaRead(int antenna) {
  String antennaName = antenna == ANTENNA_OUTER ? "الهوائي الخارجي" : "الهوائي الداخلي";   // للطباعة
  bool anyTag = false;
  for (int i = 0; i < STUDENT_COUNT; i++) {
    Student& student = students[i];
    if (!student.tagInRange) continue;
    anyTag = true;
    Serial.println("📶 " + antennaName + " عند " + checkpointName() + " قرأ بطاقة " + student.name);   // النقطة + الهوائي + الطالب
    bool completes = student.pendingAntenna != -1 && student.pendingAntenna != antenna
                     && millis() - student.pendingAt <= DIRECTION_WINDOW_MS;
    if (completes) {
      String direction = student.pendingAntenna == ANTENNA_OUTER ? "in" : "out";   // خارجي ثم داخلي = in
      student.pendingAntenna = -1;
      student.tagInRange = false;                // المرور اكتمل
      completePass(i, direction);
    } else {
      student.pendingAntenna = antenna;          // أول هوائي (أو تكرر نفس الهوائي)
      student.pendingAt = millis();
      student.reminded = false;
      Serial.println("⏳ باقي " + String(DIRECTION_WINDOW_MS / 1000) + " ثواني للهوائي الثاني (" + student.name + ")");
    }
  }
  if (!anyTag) Serial.println("⚠️ " + antennaName + " عند " + checkpointName() + ": حركة بدون بطاقة UHF في المدى — اضغط زر الطالب قبل ما يمر");
}

// مرور مكتمل: نحاول نسجّله، وبس لو انكتب فعلًا (HTTP 200 بعد المحاولات) نتحقق من مكان الطالب ونغيّر حالته.
// لو ما انكتب، الحالة المحلية تبقى كما هي بالضبط — عشان ما تختلف عن /checkpoints اللي ما فيها هذا المرور أصلًا.
// الحالة من ذاكرة ESP32: تتزامن من Firebase عند التشغيل، وتتحدث بعد كل كتابة ناجحة —
// ما نسوي GET وقت المرور عشان الحساسات ما توقف تنتظر الشبكة
void completePass(int index, const String& direction) {
  Student& student = students[index];
  bool gate = isSchoolGate();
  Serial.println(String(direction == "in" ? "➡️ داخل" : "⬅️ طالع") + " — " + student.name + " عند " + checkpointName()
                 + " · " + tripTitle(student.location));                                // الرحلة قبل المرور
  if (!postCheckpoint(index, direction)) {        // فشلت كل محاولات الإرسال
    Serial.println("❌ ما انرسل — الحالة ما تغيّرت، جرّبي المرور مرة ثانية");
    return;
  }
  Location next;
  if (!nextLocation(student.location, gate, direction == "in", next)) {
    Serial.println("❓ قراءة غير متوقعة لـ " + String(student.name) + " (مكانه: " + locationTitle(student.location)
                   + " · " + tripTitle(student.location) + ") — ما تغيّرت حالته");
    postEvent("anomaly", student.id, gate ? "schoolGate" : "busDoor");
    return;
  }
  student.location = next;
  Serial.println("🟢 " + String(student.name) + " ← " + locationTitle(next) + " · " + tripTitle(next));   // المكان الجديد ورحلته
  updateStudentStatus(index);
  checkAlarmCleared();                           // لو كان هو الطفل المنسي
}

// الانتقالات الستة المسموحة (نفس StudentLocationResolver.nextLocation في التطبيق)
bool nextLocation(Location from, bool atSchoolGate, bool goingIn, Location& to) {
  for (int i = 0; i < TRANSITION_COUNT; i++) {   // نمر على الجدول الوحيد
    const Transition& t = TRANSITIONS[i];
    if (t.from == from && t.atSchoolGate == atSchoolGate && t.goingIn == goingIn) {
      to = t.to;
      return true;                               // انتقال مسموح
    }
  }
  return false;                                  // أي شي ثاني = anomaly
}

// الرحلة اللي ينتمي لها المكان للطباعة: الذهاب لين يدخل المدرسة، والعودة من المدرسة لين يوصل البيت
String tripTitle(Location location) {
  return (location == AT_SCHOOL || location == OFF_SCHOOL || location == ON_BUS_RETURN) ? "رحلة العودة" : "رحلة الذهاب";
}

// قيمة status في Firebase (نفس StudentLocation.statusValue)
String locationValue(Location location) {
  switch (location) {
    case HOME: return "home";
    case ON_BUS: return "onBus";
    case ON_BUS_RETURN: return "onBusReturn";
    case OFF_BUS: return "offBus";
    case AT_SCHOOL: return "atSchool";
    case OFF_SCHOOL: return "offSchool";
  }
  return "home";
}

String locationTitle(Location location) {
  switch (location) {
    case HOME: return "في البيت";
    case ON_BUS: return "في الباص · ذهاب";
    case ON_BUS_RETURN: return "في الباص · عودة";
    case OFF_BUS: return "نزل من الباص";
    case AT_SCHOOL: return "في المدرسة";
    case OFF_SCHOOL: return "طلع من المدرسة · بانتظار الباص";
  }
  return "";
}

// ===================== الوزن وإنهاء الرحلة =====================
void readSeatWeight() {
  if (millis() - lastWeightReadAt < WEIGHT_READ_INTERVAL_MS) return;
  lastWeightReadAt = millis();
  seatKg = scale.get_units(1);                   // مجموع وزن المقاعد بالكيلو
  if (abs(seatKg - reportedSeatKg) >= WEIGHT_REPORT_STEP_KG) {
    Serial.println("⚖️ وزن المقاعد: " + String(seatKg, 1) + " كجم");
    updateSeatWeight(seatKg);                    // التطبيق يقراه لما السائق يضغط "تحققت"
  }
  if (alarmActive) checkAlarmCleared();
}

void checkEndTripButton() {
  if (!isButtonPressed(PIN_END_TRIP, endTripButton)) return;
  Serial.println("🛑 السائق أنهى الرحلة — نفحص الحافلة...");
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

int reportStudentsStillOnBus() {
  int count = 0;
  for (int i = 0; i < STUDENT_COUNT; i++) {
    if (students[i].location != ON_BUS && students[i].location != ON_BUS_RETURN) continue;
    Serial.println("🚨 " + String(students[i].name) + " ما زال داخل الحافلة!");
    postEvent("childLeftOnBus", students[i].id, "");
    count++;
  }
  return count;
}

bool anyStudentOnBus() {
  for (int i = 0; i < STUDENT_COUNT; i++) {
    if (students[i].location == ON_BUS || students[i].location == ON_BUS_RETURN) return true;
  }
  return false;
}

// ===================== الإنذار (LED أحمر + بازر) =====================
void startAlarm() {
  alarmActive = true;
  digitalWrite(PIN_ALARM_LED, HIGH);
  Serial.println("🔴 الإنذار شغّال — التنبيه راح للسائق، ولو ما تحقق خلال المهلة يتصعّد للمدرسة وولي الأمر (من التطبيق)");
}

// يوقف لما ما يبقى طالب onBus والوزن تحت الحد
void checkAlarmCleared() {
  if (!alarmActive || anyStudentOnBus() || seatKg >= OCCUPIED_SEAT_KG) return;
  alarmActive = false;
  digitalWrite(PIN_ALARM_LED, LOW);
  noTone(PIN_BUZZER);
  Serial.println("🟢 الإنذار وقف — الحافلة فاضية");
}

void updateAlarm() {
  if (!alarmActive || millis() - lastAlarmToggleAt < ALARM_BEEP_MS) return;
  lastAlarmToggleAt = millis();
  alarmToneOn = !alarmToneOn;
  alarmToneOn ? tone(PIN_BUZZER, BUZZER_FREQUENCY_HZ) : noTone(PIN_BUZZER);
}

// ===================== Firebase (REST عبر HTTPS) =====================
// POST /checkpoints.json — نفس حقول CheckpointPass. يرجع true لو انكتب فعلًا (HTTP 200)
bool postCheckpoint(int index, const String& direction) {
  String body = "{";
  body += "\"studentId\":\"" + String(students[index].id) + "\",";
  body += "\"checkpoint\":\"" + String(isSchoolGate() ? "schoolGate" : "busDoor") + "\",";
  body += "\"direction\":\"" + direction + "\",";
  body += "\"busId\":\"" + BUS_ID + "\",";
  body += "\"schoolId\":\"" + SCHOOL_ID + "\",";
  body += "\"timestamp\":{\".sv\":\"timestamp\"}";       // وقت خادم Firebase بالملي ثانية
  body += "}";
  return sendToFirebase("POST", "/checkpoints.json", body, "مرور " + String(students[index].name) + " " + direction);
}

// POST /events.json — نفس حقول TripEventRecord (checkpoint للقراءة غير المتوقعة فقط)
void postEvent(const String& type, const String& studentId, const String& checkpoint) {
  String body = "{";
  body += "\"type\":\"" + type + "\",";
  body += "\"studentId\":\"" + studentId + "\",";
  body += "\"busId\":\"" + BUS_ID + "\",";
  if (checkpoint.length() > 0) body += "\"checkpoint\":\"" + checkpoint + "\",";
  body += "\"timestamp\":{\".sv\":\"timestamp\"}";
  body += "}";
  sendToFirebase("POST", "/events.json", body, "حدث " + type);
}

// PATCH /data/students/{id}.json — status + statusDay (نفس CheckpointRecorder في التطبيق)
void updateStudentStatus(int index) {
  Location location = students[index].location;
  String body = "{\"status\":\"" + locationValue(location) + "\"";           // المكان
  String today = todayString();
  if (today.length() > 0) body += ",\"statusDay\":\"" + today + "\"";      // يوم الحالة
  body += "}";
  String path = "/data/students/" + String(students[index].id) + ".json";
  sendToFirebase("PATCH", path, body, "حالة " + String(students[index].name) + " = " + locationValue(location));
}

// ===================== المزامنة عند التشغيل =====================
// وقت NTP بتوقيت السعودية (Wokwi-GUEST متصل بالإنترنت)
void setupClock() {
  configTime(UTC_OFFSET_SECONDS, 0, NTP_SERVER);
  struct tm now;
  if (getLocalTime(&now, NTP_WAIT_MS)) {
    Serial.println("🕒 تاريخ اليوم: " + todayString());
  } else {
    Serial.println("⚠️ ما وصل وقت NTP — بنعتمد status بدون مقارنة اليوم");
  }
}

// "2026-12-01" أو "" لو الوقت مو متوفر
String todayString() {
  struct tm now;
  if (!getLocalTime(&now, 0)) return "";
  char buffer[11];
  strftime(buffer, sizeof(buffer), "%Y-%m-%d", &now);
  return String(buffer);
}

// يقرأ حالة كل طالب عند التشغيل
void syncStudentsFromFirebase() {
  Serial.println("🔄 مزامنة حالة الطلاب من Firebase...");
  for (int i = 0; i < STUDENT_COUNT; i++) {
    refreshLocationFromFirebase(i);
    Serial.println("   " + String(students[i].name) + " ← " + locationTitle(students[i].location));
  }
}

// حالة طالب وحد من Firebase: حالة اليوم = كما هي، يوم قديم = البيت (نفس قاعدة التطبيق)
// لو فشلت القراءة نخلي الحالة المحلية زي ما هي
void refreshLocationFromFirebase(int index) {
  String json = getFromFirebase("/data/students/" + String(students[index].id) + ".json");
  if (json.length() == 0) return;                // ما وصل رد — نكمل بالحالة المحلية
  String today = todayString();
  bool isFromToday = today.length() == 0 || jsonStringField(json, "statusDay") == today;   // بدون وقت نعتمد الحالة
  students[index].location = isFromToday ? locationFromStatus(jsonStringField(json, "status")) : HOME;
}

// قيمة status → المكان (نفس StudentLocation.statusValue في التطبيق)
Location locationFromStatus(const String& status) {
  if (status == "onBus") return ON_BUS;
  if (status == "offBus") return OFF_BUS;
  if (status == "atSchool") return AT_SCHOOL;
  if (status == "offSchool") return OFF_SCHOOL;
  if (status == "onBusReturn") return ON_BUS_RETURN;
  return HOME;                                   // home أو ما فيه قيمة
}

// يطلع قيمة نص من JSON بسيط مثل {"status":"onBus"} — بدون مكتبة JSON
String jsonStringField(const String& json, const String& key) {
  String marker = "\"" + key + "\":\"";
  int start = json.indexOf(marker);
  if (start < 0) return "";                      // الحقل مو موجود
  start += marker.length();
  int end = json.indexOf("\"", start);
  return end < 0 ? "" : json.substring(start, end);
}

// GET يرجّع نص الرد (فاضي لو فشل)
String getFromFirebase(const String& path) {
  if (WiFi.status() != WL_CONNECTED) return "";
  WiFiClientSecure client;
  client.setInsecure();
  HTTPClient http;
  http.begin(client, FIREBASE_URL + path);
  int code = http.GET();
  String body = code == HTTP_OK ? http.getString() : "";
  if (code != HTTP_OK) Serial.println("❌ Firebase رد بـ " + String(code) + " (قراءة " + path + ")");
  http.end();
  return body;
}

// PATCH /busState/bus_1.json — مجموع وزن المقاعد
void updateSeatWeight(float kilograms) {
  reportedSeatKg = kilograms;
  sendToFirebase("PATCH", "/busState/" + BUS_ID + ".json", "{\"seatWeightKg\":" + String(kilograms, 1) + "}", "وزن المقاعد");
}

// يرسل الطلب، ويعيد المحاولة لحد HTTP_MAX_ATTEMPTS مرات لو فشل (مثل -1: فشل اتصال مؤقت).
// يرجع true بس لو رد Firebase بـ 200 فعلًا — القيمة اللي تعتمد عليها completePass قبل ما تغيّر أي حالة محلية.
bool sendToFirebase(const String& method, const String& path, const String& body, const String& description) {
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("❌ ما فيه اتصال — ما انرسل: " + description);
    return false;
  }
  for (int attempt = 1; attempt <= HTTP_MAX_ATTEMPTS; attempt++) {
    WiFiClientSecure secureClient;
    secureClient.setInsecure();                  // للمحاكاة: بدون التحقق من شهادة الخادم
    HTTPClient http;
    http.begin(secureClient, FIREBASE_URL + path);
    http.addHeader("Content-Type", "application/json");
    int code = http.sendRequest(method.c_str(), body);
    if (code == HTTP_OK) {
      String attemptNote = attempt > 1 ? " (محاولة " + String(attempt) + ")" : "";
      Serial.println("☁️ انرسل لـ Firebase" + attemptNote + ": " + description);
      http.end();
      return true;
    }
    Serial.println("❌ Firebase رد بـ " + String(code) + " (محاولة " + String(attempt) + "/" + String(HTTP_MAX_ATTEMPTS) + "، " + description + "): " + http.getString());
    http.end();
    secureClient.stop();                         // نقفل الاتصال قبل أي محاولة ثانية
    if (attempt < HTTP_MAX_ATTEMPTS) delay(HTTP_RETRY_DELAY_MS);   // انتظار قصير قبل إعادة المحاولة
  }
  return false;                                  // فشلت كل المحاولات
}
