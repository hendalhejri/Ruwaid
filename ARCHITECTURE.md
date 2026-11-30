# معمارية تطبيق «رحلة آمنة» (RehlaAmena)

يتابع التطبيق رحلة الطالب في الباص المدرسي لحظة بلحظة. حساسات ESP32 (بطاقة الركوب وحساس الوزن) وموقع الـ GPS ترسل البيانات إلى Firebase Realtime Database، والتطبيق يعرضها لولي الأمر وللمدرسة.

بُني التطبيق بـ **SwiftUI** على نمط **MVVM (Model – View – ViewModel)**، وطُبّقت فيه مبادئ **Clean Code**.

---

### الصورة الكاملة: من الحساس إلى التنبيه

```
 ┌──────────────── الحافلة (ESP32 / Wokwi) ────────────────┐
 │  قارئ UHF (هوية الطالب من بعيد)   PIR خارجي + داخلي (الاتجاه) │
 │  HX711 + load cell (وزن المقاعد)  زر «إنهاء الرحلة»         │
 └───────────────────────────┬──────────────────────────────┘
                             │ HTTPS REST
                             │ POST /events {type, studentId, busId, stopId, timestamp}
                             │ PATCH /data/students/{id} {status}
                             ▼
 ┌───────────────── Firebase Realtime Database ─────────────────┐
 │ /events   /absences   /data/{students, parents, drivers,       │
 │                              buses, stops, schools}   /trip    │
 └──────────────┬─────────────────────────────────┬───────────────┘
                │ كل ٣ ثواني (REST)                │ كل ٣ ثواني
                ▼                                  ▼
 ┌──── تطبيق ولي الأمر ────┐          ┌───────── تطبيق السائق ─────────┐
 │ NotificationsViewModel   │          │ DriverSessionViewModel          │
 │  أطفال parent_01 فقط      │          │  حافلة اليوم فقط (أساسي/بديل)    │
 └───────────┬──────────────┘          └───────────────┬────────────────┘
             └──────────────┬──────────────────────────┘
                            ▼
              NotificationSending (LocalNotificationService)
                 بانر + صوت · العاجل .timeSensitive · شاشة حمراء للسائق
```

---

## ١. هيكل المشروع

```
RehlaAmena/
├── App/                 نقطة البداية والإعدادات
│   ├── RehlaAmenaApp.swift
│   └── Config.swift         كل الثوابت: رابط Firebase، المسارات، الفترات، أسماء الحقول
│
├── Models/              بيانات فقط (structs و enums) بدون منطق
│   ├── LiveTrip.swift        حالة الرحلة كما تصل من Firebase
│   ├── Student.swift · Bus.swift · Child.swift · History.swift
│   ├── TripEvent.swift · AttentionAlert.swift
│   ├── Location.swift        Coordinate, LocationReading, TripPoint, TripLocationUpdate
│   ├── Outgoing.swift        AbsenceReport, LeaderMessage
│   ├── TripEventRecord.swift TripEventType + حدث من /events
│   ├── StudentProfile.swift  طالب من /data/students
│   ├── AppNotification.swift تنبيه جاهز (ما يعرف محلي ولا Push)
│   ├── UIModels.swift        UserRole, TripStepInfo
│   └── MockData.swift        بيانات تجريبية مؤقتة
│
├── Services/            كل تواصل مع العالم الخارجي، وكل Service خلفه protocol
│   ├── FirebaseClient.swift        protocol FirebaseRequesting (طلبات REST المشتركة)
│   ├── FirebaseTripService.swift   protocol TripRemoteService
│   ├── FirebaseEventService.swift  protocols TripEventFeed + TripEventPublishing
│   ├── FirebaseStudentService.swift protocol StudentDirectory
│   ├── FirebaseDriverService.swift protocol DriverDirectory (السائقين والحافلات والتكليف)
│   ├── BusAssignmentResolver.swift protocol BusAssignmentResolving (الأساسي والبديل)
│   ├── FirebasePlacesService.swift protocol PlacesDirectory (المحطات والمدارس)
│   ├── FirebaseParentService.swift protocol ParentDirectory
│   ├── FirebaseAbsenceService.swift protocol AbsenceRegistry
│   ├── FamilyService.swift         protocol FamilyDirectory (أطفال ولي الأمر)
│   ├── NewItemsFilter.swift · Skippable.swift · FlexibleString.swift · FirebasePath.swift · DayFormatter.swift
│   ├── NotificationService.swift   protocol NotificationSending + willPresent
│   ├── EventCursorStore.swift      protocol EventCursorStoring (آخر timestamp)
│   ├── LocationService.swift       protocol LocationProviding (GPS)
│   ├── TripFileLoader.swift        protocol TripFileLoading  (ملف CSV)
│   ├── DistanceService.swift       protocol DistanceMeasuring
│   ├── ScreenAwakeService.swift    protocol ScreenAwakeControlling
│   ├── ErrorLogger.swift           protocol ErrorLogging
│   └── AppErrors.swift             enums الأخطاء برسائل عربية
│
├── ViewModels/          الحالة والمنطق (@MainActor + ObservableObject)
│   ├── LiveTripViewModel.swift (+Parent, +School)   مصدر الرحلة المشترك
│   ├── FamilyViewModel.swift (+Presentation)          أطفال ولي الأمر الحقيقيين وحالتهم وأحداثهم وبلاغ الغياب
│   ├── SchoolAlertsViewModel.swift      تنبيهات "طفل داخل الحافلة" اليوم لكل الحافلات (لوحة المدرسة)
│   ├── BusModeViewModel.swift · TripReplayViewModel.swift
│   ├── AbsenceReportViewModel.swift · ContactLeaderViewModel.swift
│   ├── NotificationsViewModel.swift      يربط الأحداث بالتنبيهات
│   ├── EventSimulatorViewModel.swift     شاشة محاكاة الأحداث (مؤقتة، حسب ولي أمر/سائق)
│   ├── SubstituteAssignmentViewModel.swift تكليف السائق البديل (يمثّل إدارة المدرسة)
│   ├── DriverSessionViewModel.swift (+Alerts, +Presentation)   مصدر بيانات السائق المشترك
│   ├── DriverLoginViewModel.swift
│   ├── NotificationsListViewModel.swift · HistoryViewModel.swift · SettingsViewModel.swift
│   ├── WelcomeViewModel.swift · ParentLoginViewModel.swift · VerificationCodeViewModel.swift
│   ├── SchoolLoginViewModel.swift · SchoolStudentsViewModel.swift · RootViewModel.swift
│   └── Presentation/   StatusPresentation + TripEventTypePresentation (النص العربي لكل حدث)
│
├── Views/               الشاشات فقط: بدون URLSession أو CoreLocation أو منطق
│   ├── Root/  Login/  Parent/  School/  Driver/  Demo/
│   └── Components/      مكوّنات مشتركة (AlertCard, EventRow, LiveBadge, Theme ...)
│
└── Resources/           demo_bus_trip.csv و Assets.xcassets

RehlaAmenaTests/         اختبارات XCTest (٣١ اختبار)
├── TestDoubles.swift         Firebase وهمي + تنبيهات وسجل وهميين
├── BusAssignmentResolverTests.swift · DriverEventFilteringTests.swift
└── ParentNotificationFilteringTests.swift · ServiceFilteringTests.swift · FamilyViewModelTests.swift · SchoolAlertsViewModelTests.swift

ESP32/
├── Wokwi/               sketch.ino · diagram.json · libraries.txt (محاكاة الحساسات)
├── RehlaAmena/          الكود الأول للقطع الحقيقية (RC522)
└── WOKWI_STEPS.md       خطوات التشغيل والسيناريوهات
```

مجلد `RehlaAmena` في Xcode مجلد متزامن (File System Synchronized Group)، فأي ملف ينحط داخله ينضاف للـ Target تلقائيًا. ملفات Swift تروح للـ Sources، والـ CSV والأصول تروح لـ Copy Bundle Resources.

### مسؤولية كل طبقة

| الطبقة | تعرف عن | ما تعرف عن |
|---|---|---|
| **View** | الـ ViewModel، والمكوّنات المشتركة | Firebase، الـ GPS، الملفات |
| **ViewModel** | الـ protocols حق الـ Services، والـ Models | SwiftUI (ألوان وخطوط)، URLSession، CoreLocation |
| **Service** | الـ Models و Config | الشاشات والـ ViewModels |
| **Model** | لا شيء | كل شيء |

---

## ٢. كيف تمشي البيانات من Firebase إلى الشاشة

### المسار الأول: ولي الأمر يشوف حالة الطالب (قراءة)

```
 ┌──────────┐   PATCH /trip.json    ┌──────────────────────┐
 │  ESP32   │ ────────────────────▶ │  Firebase Realtime   │
 │ (حساسات) │                       │      Database        │
 └──────────┘                       └──────────┬───────────┘
                                               │ GET /trip.json كل ٣ ثواني
                                               ▼
                                   ┌──────────────────────────┐
                                   │   FirebaseTripService    │  Services
                                   │  fetchTrip() → LiveTrip  │
                                   └──────────┬───────────────┘
                                              │ LiveTrip أو TripServiceError
                                              ▼
                                   ┌──────────────────────────┐
                                   │    LiveTripViewModel     │  ViewModels
                                   │  @Published trip         │
                                   │  studentStatus, events,  │
                                   │  parentAlerts, tripSteps │
                                   └──────────┬───────────────┘
                                              │ @EnvironmentObject
                       ┌──────────────┬───────┴──────┬────────────────┐
                       ▼              ▼              ▼                ▼
                   HomeView      MapScreen   NotificationsView  SchoolBusesView   Views
```

1. ‏`ParentTabView` (أو `SchoolHomeView`) ينشئ نسخة وحدة من `LiveTripViewModel` بـ `@StateObject`، ويشغّل `startPolling()` داخل `.task`.
2. كل ٣ ثواني (`Config.Polling.tripRefreshInterval`) ينادي الـ ViewModel الدالة `tripService.fetchTrip()`.
3. ‏`FirebaseTripService` يرسل الطلب ويتأكد إن الرد رقمه 200، ثم يحوّل JSON إلى `LiveTrip`. لو صار أي خطأ يرمي `TripServiceError`.
4. الـ ViewModel يحدّث `@Published var trip`، فتنعاد رسمة كل الشاشات اللي تقرأ منه تلقائيًا.
5. الشاشات ما تحسب شي. تقرأ قيم جاهزة مثل `session.tripSteps` و `session.homeAlert`.

### المسار الثاني: وضع الباص (كتابة)

```
 GPS الجوال ─▶ LocationService ─▶ BusModeViewModel ─▶ FirebaseTripService ─▶ Firebase /trip
 (CLLocation)   (LocationReading)   (كل ٣ ثواني)       (PATCH lat,lng,...)         │
                                                                                   ▼
                                                     ولي الأمر يشوف الباص يتحرك على الخريطة
```

وإعادة الرحلة الحقيقية تمشي بنفس الطريقة، بس المصدر هو `TripFileLoader` (ملف CSV من بيانات Geolife) بدل الـ GPS.

### لماذا ViewModel مشترك لحالة الرحلة؟

حالة الرحلة وحدة، وتعرضها أكثر من شاشة في نفس الوقت (الرئيسية، الخريطة، التنبيهات، ملف الطفل). لو كان لكل شاشة نسخة خاصة، بيصير عندنا أكثر من طلب لـ Firebase كل ٣ ثواني، وممكن تختلف الحالة بين الشاشات. عشان كذا:
- ‏**`LiveTripViewModel`** هو مصدر الحقيقة الوحيد (Single Source of Truth)، ويتوزع على الشاشات عن طريق `@EnvironmentObject`.
- الشاشات اللي لها حالة أو منطق خاص (نموذج الغياب، الرسائل، البحث، وضع الباص...) لها ViewModel خاص فيها، والـ Services تنمرر له في `init`.

---

## ٣. مبادئ Clean Code المطبّقة

### ١) أسماء واضحة تشرح نفسها

**قبل:**
```swift
@Published var speedUp: Double = 5
private var task: Task<Void, Never>?
func load() { ... }
```
**بعد:**
```swift
@Published var speedMultiplier = Config.TripReplay.defaultSpeedMultiplier
private var replayTask: Task<Void, Never>?
func loadTrip() { ... }
```

### ٢) كل دالة تسوي شي واحد وتكون قصيرة

**قبل** (`TripReplayer.run()`): دالة وحدة فيها قرار الإرسال وحساب الانتظار والنوم والتقدم:
```swift
if isLast || lastSentOriginalTime == nil ||
    p.time.timeIntervalSince(lastSentOriginalTime!) >= sendEvery * speedUp {
    await send(p, speedKmh: speed(at: currentIndex))
    lastSentOriginalTime = p.time
}
let gap = points[currentIndex + 1].time.timeIntervalSince(p.time) / speedUp
let wait = min(max(gap, 0.05), 5)
try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
```
**بعد**: كل خطوة في دالة لها اسم:
```swift
if shouldSend(point, lastSentPointTime: lastSentPointTime) {
    await send(point, speedKmh: speedKmh(at: currentIndex))
    lastSentPointTime = point.time
}
let didFinishWaiting = await sleep(seconds: delayBeforeNextPoint())
```

### ٣) لا تكرار

**قبل**: نفس كود تجهيز الطلب وإرساله كان مكتوب ٣ مرات (في `LiveTripStore` و `BusModeView` و `TripReplayView`):
```swift
var request = URLRequest(url: firebaseURL)
request.httpMethod = "PATCH"
request.setValue("application/json", forHTTPHeaderField: "Content-Type")
request.httpBody = try? JSONSerialization.data(withJSONObject: body)
let (_, response) = try await URLSession.shared.data(for: request)
```
**بعد**: صار دالة وحدة في `FirebaseTripService` تستخدمها كل العمليات:
```swift
private func sendJSON(_ body: [String: Any], to path: String, method: HTTPMethod) async throws {
    var request = try makeRequest(path: path, method: method)
    request.setValue(Config.HTTP.jsonContentType, forHTTPHeaderField: Config.HTTP.contentTypeHeader)
    request.httpBody = try encode(body)
    _ = try await perform(request)
}
```
ونفس الشي سوّيناه لشارة «مباشر» (`LiveBadge`)، ورابط الاتصال بالقائد (`ContactLinks`)، وتنسيق التاريخ (`Date.arabicFullDay`)، وحساب مجموع الطلاب.

### ٤) لا أرقام أو نصوص سحرية

**قبل:**
```swift
try? await Task.sleep(for: .seconds(3))
manager.distanceFilter = 5
"speedKmh": max(location.speed, 0) * 3.6
```
**بعد:**
```swift
try await Task.sleep(for: Config.Polling.tripRefreshInterval)
manager.distanceFilter = Config.BusMode.distanceFilterMeters
speedKmh: max(location.speed, 0) * Config.Units.kmhPerMeterPerSecond
```
وأنواع الأحداث اللي يكتبها ESP32 صارت enum بدل نصوص (نفس القيم حرفيًا في Firebase):
```swift
enum TripEventType: String, Codable, CaseIterable {
    case boarded, droppedAtSchool, droppedAtHome, childLeftOnBus, busApproaching
}
```

### ٥) معالجة أخطاء واضحة بدل `try?`

**قبل**: الخطأ يختفي بدون أي أثر:
```swift
if let (data, _) = try? await URLSession.shared.data(from: url),
   let newTrip = try? JSONDecoder().decode(LiveTrip.self, from: data) {
    trip = newTrip
}
```
**بعد**: كل نوع خطأ له case في enum، ومعه رسالة عربية:
```swift
enum TripServiceError: LocalizedError {
    case notConfigured
    case requestFailed(underlying: Error)
    case unexpectedStatus(code: Int)
    case decodingFailed
    ...
    var errorDescription: String? { ... "تعذّر قراءة بيانات الرحلة من Firebase" ... }
}

do {
    trip = try await tripService.fetchTrip()
} catch {
    record(error, context: "قراءة الرحلة")   // يحفظ الخطأ ويطبعه في الـ console
}
```
الأخطاء تنعرض للمستخدم فقط في الشاشات اللي كانت أصلًا تعرض رسالة خطأ (وضع الباص وإعادة الرحلة)، وبنفس المكان والشكل. باقي الشاشات تسجّل الخطأ في الـ console عن طريق `ErrorLogging`، وما تغيّر شكلها.

### ٦) كل ملف مسؤولية وحدة، والشاشات الكبيرة مقسّمة

**قبل**: `BusModeView.swift` كان فيه الواجهة ومعها كلاس `BusLocationSender`، اللي يتعامل مع CoreLocation و URLSession ويمنع إطفاء الشاشة في نفس الوقت. و`SchoolViews.swift` كان فيه ٨ شاشات.

**بعد**:
- `Views/Demo/BusModeView.swift`: الواجهة فقط.
- `ViewModels/BusModeViewModel.swift`: الحالة والمنطق.
- `Services/LocationService.swift`: الـ GPS.
- `Services/FirebaseTripService.swift`: الإرسال.
- `Services/ScreenAwakeService.swift`: منع إطفاء الشاشة.
- ‏`SchoolViews.swift` انقسم إلى ٨ ملفات داخل `Views/School/`.
- الشاشات الكبيرة انقسمت إلى subviews، مثل `HomeHeader` و `RecentActivitySection` و `MapStatusBar` و `TripOptionRow`.

### ٧) حقن الاعتماديات (Dependency Injection)

كل ViewModel يستقبل الـ Services عن طريق protocols في `init`. هذا يخلي الكود قابل للاختبار، لأننا نقدر نمرر خدمة وهمية بدل Firebase:
```swift
init(locationService: LocationProviding,
     tripService: TripRemoteService,
     screenAwake: ScreenAwakeControlling) { ... }

convenience init() {   // التطبيق يستخدم الخدمات الحقيقية
    self.init(locationService: LocationService(), tripService: FirebaseTripService(), screenAwake: ScreenAwakeService())
}
```

---

## ٤. التنبيهات لولي الأمر

### الفكرة

لما يصير حدث في الرحلة (ركب، وصل المدرسة، نزل عند البيت، بقي في الحافلة، الحافلة تقترب)، ينكتب في Firebase تحت `/events`. التطبيق يكتشف الحدث الجديد، ويتأكد إن الطفل يخص ولي الأمر الحالي، وبعدها يطلّع تنبيه.

### شكل البيانات في Firebase

```
/events/{eventId}
    type:      "boarded" | "droppedAtSchool" | "droppedAtHome" | "childLeftOnBus" | "busApproaching"
    studentId: "student_01"
    busId:     "bus_1"
    stopId:    "stop_10"
    timestamp: 1764400000000      ← ملي ثانية منذ ١٩٧٠ (المحاكاة تستخدم وقت الخادم {".sv":"timestamp"})

/data/students/{studentId}
    name:      "سلمان العبدالله"
    parentId:  "parent_01"
    busId:     "bus_1"
    stopId:    "stop_10"
```

| النوع | نص التنبيه | الأولوية |
|---|---|---|
| `boarded` | ركب [اسم الطفل] الحافلة | عادية |
| `droppedAtSchool` | وصل [اسم الطفل] المدرسة | عادية |
| `droppedAtHome` | نزل [اسم الطفل] عند البيت | عادية |
| `childLeftOnBus` | ⚠️ تنبيه عاجل: [اسم الطفل] ما زال داخل الحافلة بعد انتهاء الرحلة | عالية `.timeSensitive` |
| `busApproaching` | الحافلة على بعد دقائق من محطتك | عادية |

### مسار التنبيه

```
 ESP32 / شاشة المحاكاة
        │ POST /events
        ▼
 ┌──────────────────┐   كل ٣ ثواني   ┌──────────────────────┐
 │  Firebase        │ ◀───────────── │ FirebaseEventService │  الأحداث الأحدث من آخر timestamp فقط
 │  /events         │                │  + EventCursorStore  │  (المؤشر محفوظ في UserDefaults)
 │  /data/students  │                └──────────┬───────────┘
 └────────▲─────────┘                           │ [IdentifiedTripEvent]
          │                                     ▼
          │  FirebaseStudentService  ┌──────────────────────────┐
          └───────────────────────── │  NotificationsViewModel  │  ١) يجيب الطالب
                                     │                          │  ٢) parentId == ولي الأمر الحالي؟
                                     │                          │  ٣) يبني AppNotification بالنص العربي
                                     └──────────┬───────────────┘
                                                │ NotificationSending
                                                ▼
                                     ┌──────────────────────────┐
                                     │ LocalNotificationService │  UNUserNotificationCenter
                                     └──────────┬───────────────┘
                                                ▼
                                     تنبيه على الشاشة (حتى والتطبيق مفتوح: willPresent)
```

### قرارات التصميم

- **الإذن بعد تسجيل الدخول:** `NotificationsViewModel` ينشئه `ParentTabView`، وهذي الشاشة ما تظهر إلا بعد دخول ولي الأمر. أول خطوة في `start()` هي طلب الإذن. حساب المدرسة ما يطلب إذن التنبيهات أصلًا.
- **ما يتكرر نفس التنبيه:** الخدمة تحفظ آخر `timestamp` شافته، وترجّع الأحداث اللي بعده فقط. ومعرّف كل تنبيه هو مفتاح الحدث في Firebase، فحتى لو انطلب نفس الحدث مرتين، iOS يستبدل التنبيه بدل ما يضيف واحد ثاني.
- **أول تشغيل:** الأحداث القديمة اللي في Firebase ما تطلع كتنبيهات. نبدأ من آخر حدث موجود.
- **القراءة بدون فهرس:** نستخدم `orderBy="$key"&limitToLast=50`، والترتيب بالمفتاح ما يحتاج `.indexOn` في قواعد Firebase.
- **الحدث التالف ما يوقف الباقي:** لو حدث نوعه غير معروف أو ناقص حقول، نتجاوزه ونكمل باقي الأحداث.
- **willPresent:** ‏`NotificationPresentationDelegate` ينركّب عند تشغيل التطبيق، ويرجّع `[.banner, .list, .sound]` عشان التنبيه يطلع حتى والتطبيق مفتوح.
- **شاشة «محاكاة الأحداث» (مؤقتة):** مكانها في الإعدادات تحت «أدوات العرض (مؤقت)». فيها زر لكل نوع حدث، وتقدرين تختارين الطفل: طفلك (يطلع تنبيه) أو طفل لولي أمر ثاني (ما يطلع تنبيه)، عشان تثبتين قدام الدكتورة إن الفلترة شغالة. أول ضغطة تكتب الطفلين التجريبيين في `/data/students`.

### الفرق بين التنبيه المحلي والـ Push

| | محلي (المرحلة الحالية) | Push (APNs / Firebase Cloud Messaging) |
|---|---|---|
| مين يطلّع التنبيه | التطبيق نفسه على الجوال | خادم Apple يوصله للجوال |
| يشتغل والتطبيق مقفول؟ | ❌ لازم يكون التطبيق مفتوح أو في الخلفية لفترة قصيرة، لأن الفحص يصير داخل التطبيق | ✅ يوصل حتى لو التطبيق مقفول أو الجوال مقفول |
| يحتاج حساب Apple Developer مدفوع | ❌ لا | ✅ نعم (شهادة APNs) |
| يحتاج خادم | ❌ لا، التطبيق يقرأ Firebase مباشرة | ✅ نعم: Cloud Function تسمع على `/events` وترسل |
| استهلاك البطارية والنت | أعلى، لأن التطبيق يفحص كل ٣ ثواني | أقل، لأن الجوال ينتظر بدون ما يفحص |
| `.timeSensitive` | ينطلب في الكود، بس يحتاج صلاحية Time Sensitive عشان يتخطى وضع التركيز | نفس الشي، والصلاحية تنضاف مع الحساب المدفوع |
| مناسب لـ | العرض والتجربة قبل التسليم | الإطلاق الفعلي، لأن تنبيه «بقي في الحافلة» لازم يوصل حتى لو الجوال في الجيب |

### خطة الترقية إلى Push

بما إن `NotificationsViewModel` يتعامل مع protocols بس، الترقية ما تحتاج أي تغيير في الشاشات:

1. **الحساب:** التسجيل في Apple Developer Program، ثم تفعيل Push Notifications و Time Sensitive Notifications في Signing & Capabilities.
2. **التطبيق:** إضافة Firebase Messaging، وتسجيل الجهاز في APNs، وحفظ FCM token لكل ولي أمر في `/data/parents/{parentId}/tokens`.
3. **الخادم:** كتابة Cloud Function تسمع على `onCreate("/events/{id}")`. تقرأ الطالب من `/data/students`، وتجيب tokens حق ولي أمره، وترسل التنبيه بنفس النصوص (`interruption-level: time-sensitive` للعاجل). منطق الفلترة اللي في `NotificationsViewModel` ينتقل للخادم.
4. **التبديل في التطبيق:** إنشاء `PushNotificationService: NotificationSending` اللي يطلب الإذن ويسجّل الـ token. الاستطلاع كل ٣ ثواني يتوقف لأن الخادم صار هو اللي يرسل. ‏`NotificationPresentationDelegate` يبقى زي ما هو، لأن willPresent يشتغل مع Push بنفس الطريقة.
5. **التنظيف:** حذف شاشة المحاكاة (أو تخليتها للمطورين فقط) بعد ما تصير حساسات ESP32 تكتب `/events` مباشرة.

---

## ٥. مسار السائق

### الأدوار

شاشة الترحيب فيها ثلاث أدوار (`enum UserRole`): ولي أمر، المدرسة، سائق. السائق يدخل برمزه (مثل `1001`). التطبيق يدور في `/data/drivers` على السائق اللي حقل `code` حقه يطابق الرمز، وحافلته تتحدد من `/data/buses` (شوفي قسم «الصلاحيات والسائق البديل»). الحقل `code` ينقرى صح سواء انحفظ رقم أو نص (`FlexibleString`). في نسخة التطوير (DEBUG) فقط، يظهر تحت الخانة سطر «للتجربة: 1001 / 1002 / 1003 / 1004 (بديل)».

### البيانات

```
/data/drivers/{driverKey}  { code, name?, phone?, isSubstitute? }   ← الحافلة ما تنحفظ هنا
/data/buses/{busId}        { plate, schoolId, primaryDriverId, studentCount,
                             substitute: { driverId, from, to } }   ← "" = ما فيه بديل
/data/parents/{parentId}   { name, phone }
/data/students/{studentId} { name, parentId, busId, stopId, grade, status, tagId }
/data/parents/{parentId}   { name, phone, childIds }
/data/stops/{stopId}       { name, lat, lng }      ← اسم نقطة التوقف
/data/schools/{schoolId}   { name, ... }           ← اسم المدرسة
/absences/{absenceId}      { studentId, busId, date: "yyyy-MM-dd", reason?, trip, createdAt }
```

### الشاشات

| الشاشة | المحتوى |
|---|---|
| `DriverHomeView` | رقم الحافلة، المدرسة، عدد الحاضرين والغائبين اليوم، آخر التنبيهات |
| `DriverStudentsView` | طلاب حافلتي: الاسم، الصف، نقطة التوقف، حاضر/غائب، ولي الأمر ورقمه مع زر اتصال |
| `DriverAlertsView` | سجل التنبيهات: الغياب + طفل داخل الحافلة |
| `ChildLeftOnBusAlertView` | شاشة حمراء كاملة تطلع فورًا لما يوصل حدث `childLeftOnBus` لحافلته |

كلها تقرأ من `DriverSessionViewModel`، وهو مصدر الحقيقة الوحيد لمسار السائق، بنفس فكرة `LiveTripViewModel` عند ولي الأمر.

### كيف يشوف السائق طلاب حافلته فقط

الفلترة تصير في الطبقات اللي تحت، مو في الواجهة:
1. ‏`DriverSessionViewModel` ياخذ `busId` من سجل السائق في Firebase، مو من أي شي يدخله المستخدم.
2. ‏`FirebaseStudentService.students(onBus:)` يرجّع طلاب هذي الحافلة فقط، فالشاشة ما تستلم أبدًا طلاب حافلة ثانية.
3. ‏`FirebaseAbsenceService.fetchAbsenceUpdate(forBus:)` يرجّع بلاغات هذي الحافلة فقط.
4. أحداث `childLeftOnBus` تنفلتر بـ `busId` حق الحدث.

> ⚠️ هذا يحمي الواجهة، بس الحماية الحقيقية لازم تكون في **Firebase Security Rules** لما يصير فيه تسجيل دخول حقيقي (Firebase Auth)، لأن أي أحد عنده رابط قاعدة البيانات يقدر يقرأها مباشرة.

### التنبيهات بدون تكرار

- ‏**`FirebaseEventService`**: نفس الخدمة حق ولي الأمر، بس بمؤشر (cursor) خاص بالسائق، عشان لو الدورين على نفس الجهاز ما ياخذ واحد أحداث الثاني.
- ‏**`NotificationService`**: نفس الخدمة. تنبيه الطفل داخل الحافلة يطلع بأولوية `.timeSensitive`، وتنبيه الغياب يطلع بأولوية عادية.
- ‏**`NewItemsFilter`**: منطق «الجديد فقط بعد آخر timestamp» صار مشترك بين الأحداث والغياب.
- ‏**`Skippable<T>`**: تجاوز العنصر التالف صار مشترك بين الأحداث والغياب.
- ‏**`FirebaseClient` و `FirebasePath`**: كل خدمات Firebase تستخدمها.

### الغياب من ولي الأمر إلى السائق

```
ولي الأمر: شاشة بلاغ الغياب (اليوم/غداً)
   └─▶ LiveTripViewModel.reportAbsence ─▶ FirebaseAbsenceService.submit ─▶ POST /absences
                                                                              │
السائق: DriverSessionViewModel (كل ٣ ثواني) ◀── fetchAbsenceUpdate(forBus:) ◀─┘
   ├─▶ الطالب يظهر «غائب» في طلاب حافلتي (لو date = اليوم)
   ├─▶ سطر في سجل التنبيهات
   └─▶ تنبيه محلي: "[اسم الطفل] غائب اليوم"
```

### بيانات العرض

كل البيانات في `/data` (سائقين، حافلات، طلاب، أولياء أمور، محطات، مدارس) وهمية ومرفوعة يدويًا في Firebase، والتطبيق يقراها كما هي وما يكتب فيها. الكتابات الوحيدة: `/events` و`/absences` و`/data/students/{id}/status` (من ESP32) و`/data/buses/{id}/substitute` (من شاشة المحاكاة كإدارة المدرسة).

---

## ٦. الصلاحيات والسائق البديل

### القاعدة

السائق ما ياخذ صلاحياته من سجله. ياخذها من **تكليف اليوم** في `/data/buses`، اللي تحدده إدارة المدرسة. كذا لو تغيّر السائق ما نحتاج نعدّل بياناته، نعدّل الحافلة بس.

```
/data/buses/bus_1
    primaryDriverId: "driver_1"                 ← السائق الأساسي
    studentCount: 11
    substitute: { driverId: "driver_4",         ← البديل ("" = ما فيه)
                  from: "2026-11-30",           ← من (شامل)
                  to:   "2026-12-06" }          ← إلى (شامل)

/data/drivers/driver_4
    code: "1004", isSubstitute: true            ← احتياطي بدون حافلة ثابتة
```

### تحديد الحافلة (`BusAssignmentResolver`)

دالة بحتة بدون شبكة: تاخذ السائق والحافلات وتاريخ اليوم، وترجّع `DriverAssignment`:

| الحالة | النتيجة | اللي يشوفه السائق |
|---|---|---|
| أساسي لحافلة، وما فيه بديل فعّال اليوم | `.primary(busId)` | حافلته كاملة |
| مكلّف كبديل، واليوم بين `from` و `to` | `.substitute(busId, from, until)` | هذي الحافلة فقط + شارة «سائق بديل حتى [تاريخ]» |
| أساسي، بس حافلته عليها بديل فعّال اليوم | `.replacedBySubstitute(busId, until)` | «تم تكليف سائق بديل لحافلتك حتى [تاريخ]»، وما يشوف أي طلاب أو تنبيهات |
| ما له أي حافلة فعّالة | `.unassigned` | «لا توجد حافلة مسندة لك اليوم» |

التواريخ بصيغة `yyyy-MM-dd`، وهذي الصيغة تترتب صح لما نقارنها كنص (`from <= today <= to`). اختبرت الدالة بعشر حالات: بدون بديل، بديل فعّال، تكليف يبدأ بكرة، تكليف انتهى أمس، يوم واحد، وسائق ثاني ما يتأثر.

### وين تنطبّق الصلاحية

الواجهة ما تقرر شي. كل شي يتفلتر قبل ما يوصلها:

```
DriverSessionViewModel (كل ٣ ثواني)
  ├─ syncAssignment(): allBuses() → BusAssignmentResolver → assignment.activeBusId
  │     ولو تغيّرت الحافلة: نمسح كل بيانات الحافلة السابقة ونحمّل الجديدة
  ├─ students(onBus: activeBusId)          ← StudentService: طلاب الحافلة فقط
  ├─ parents لطلاب الحافلة فقط             ← من parentId حق كل طالب في القائمة
  ├─ fetchAbsenceUpdate(forBus:)           ← AbsenceService: غياب الحافلة فقط
  └─ أحداث childLeftOnBus بـ busId الحافلة ← فلترة في الـ ViewModel
بدون activeBusId (بديل مكانه أو ما له حافلة) ← ما نطلب أي طلاب أو غياب أو أحداث أصلًا
```

- **التكليف يتحدث مباشرة:** نعيد التحقق كل دورة. فلو كلّفت الإدارة بديل والسائق الأساسي فاتح التطبيق، تختفي بياناته ويطلع له السبب خلال ٣ ثواني.
- **البديل يشوف من بداية تكليفه بس:** سجل التنبيهات وتنبيهات الغياب للبديل تبدأ من `from`، فما يشوف تاريخ الحافلة قبل تكليفه.
- **مؤشر تنبيهات لكل سائق:** المؤشر محفوظ باسم كل سائق (`...driver.lastSeenTimestamp.driver_4`)، عشان الأساسي والبديل على نفس الجهاز ما ياخذ واحد تنبيهات الثاني.

> ⚠️ هذي الصلاحيات تنطبّق داخل التطبيق. الحماية الحقيقية تحتاج Firebase Auth و Security Rules تتحقق من نفس القاعدة على الخادم.

### المحاكاة (تمثّل إدارة المدرسة)

- **تكليف سائق بديل:** نختار حافلة ومدة (يوم أو أسبوع من اليوم)، فيكتب في `/data/buses/{busId}/substitute`. وزر «إلغاء التكليف» يرجّع القيم فاضية.
- **خيارات الطفل حسب مين فتح الشاشة:**
  - السائق: «[الاسم] — في حافلتك» و«[الاسم] — حافلة ثانية (اختبار: لازم ما يوصلك تنبيه)».
  - ولي الأمر: «[الاسم] — طفلك» و«[الاسم] — طفل ولي أمر آخر (اختبار)».
- **«ولي أمر سجّل غياب»** (للسائق): يكتب في `/absences` بلاغ اليوم للطالب المختار.

### سيناريو العرض

1. ادخلي بـ **1001** ← حافلة أ ب ج 1001 و١١ طالب.
2. من الإعدادات ← محاكاة الأحداث ← «تكليف سائق بديل»: اختاري حافلة 1001 ثم «يوم» ثم «تكليف».
3. خلال ٣ ثواني تطلع رسالة **«تم تكليف سائق بديل لحافلتك حتى …»** وتختفي القائمة.
4. سجّلي خروج وادخلي بـ **1004** ← حافلة 1001 فقط، مع شارة **«سائق بديل حتى …»**.
5. من المحاكاة ← «… — حافلة ثانية (اختبار)» ← «بقي داخل الحافلة»: **ما يوصل شي**. وبعدها «… — في حافلتك»: **الشاشة الحمراء**.
6. «إلغاء التكليف» ← خلال ٣ ثواني يطلع للبديل «لا توجد حافلة مسندة لك اليوم».

---

## ٧. الأدوار ومبدأ أقل صلاحية (Least Privilege)

كل دور ياخذ أقل بيانات يحتاجها عشان يسوي شغله، والفلترة تصير **قبل** ما توصل البيانات للشاشة: في الـ Service والـ ViewModel.

| الدور | يشوف | ما يشوف | وين تنطبّق |
|---|---|---|---|
| **ولي الأمر** | تنبيهات أطفاله (`parentId` = هويته)، وبلاغات غيابهم | أطفال غيره وأحداثهم | `NotificationsViewModel.belongsToCurrentParent` |
| **السائق الأساسي** | طلاب حافلته اليوم، وأولياء أمورهم وأرقامهم، وغيابهم، وأحداث «طفل داخل الحافلة» لحافلته | باقي الحافلات. ولو فيه بديل مكانه اليوم: **لا شيء** | `BusAssignmentResolver` ← `students(onBus:)` و`fetchAbsenceUpdate(forBus:)` وفلترة الأحداث |
| **السائق البديل** | الحافلة المكلّف فيها فقط، وفي فترة التكليف فقط، وتنبيهاتها من بداية تكليفه | تاريخ الحافلة قبل تكليفه، وأي حافلة ثانية | نفس الشي + `isWithinAssignment` |
| **المدرسة** | كل الباصات والطلاب (لوحة تجريبية) | — | — |
| **إدارة المدرسة** (نموذج: صفحة المحاكاة) | تكليف وإلغاء السائق البديل | — | تظهر في Debug فقط |

مثال: لما ينكلّف بديل، السائق الأساسي **يفقد** صلاحية حافلته خلال ٣ ثواني، حتى لو التطبيق مفتوح، لأن التكليف ينفحص كل دورة. كل هذا مغطى باختبارات `DriverEventFilteringTests`.

---

## ٨. حدود النموذج الأولي

- **قواعد Firebase مفتوحة (Security Rules):** أي أحد عنده الرابط يقدر يقرأ ويكتب، وهذا مقبول هنا **لأن كل البيانات وهمية** (الأسماء فيها «(وهمي)»). الصلاحيات أعلاه تنطبّق داخل التطبيق. في المنتج الحقيقي لازم:
  1. **Firebase Auth** لتسجيل دخول حقيقي (ولي أمر، وسائق، وإدارة).
  2. **Security Rules** تطبّق نفس القواعد على الخادم، مثلًا السائق ما يقرأ `/data/students/{id}` إلا لو `busId` = حافلته المكلّف فيها اليوم.
  3. نقل الكتابة على `/events` لحساب جهاز ESP32 خاص.
- **هوية المستخدم تجريبية:** ولي الأمر ثابت `parent_01`، والسائق يدخل برمز بدون كلمة مرور.
- **التنبيهات محلية:** توصل والتطبيق مفتوح أو في الخلفية لفترة قصيرة بس (شوفي «خطة الترقية إلى Push» فوق).
- **بيانات Geolife:** رحلة «إعادة رحلة حقيقية» مأخوذة من بيانات **Geolife (Microsoft Research) في بكين**، **للاختبار فقط**، عشان نجرب الخريطة بحركة GPS حقيقية. ما تمثل مسارات الرياض.
- **شاشات ولي الأمر:** تعرض أطفال `parent_01` الحقيقيين من `/data` بنفس تصميم Sketch: الاسم، والصف، والمدرسة، واللوحة، وبطاقة UHF، والحي، والحالة من `status` وأحداث اليوم، والأفعال حسب جنس الطفل. وقائد المركبة هو سائق حافلة الطفل اليوم (أو البديل). ما فيه رقم مقعد في البيانات، فيظهر «غير محدد». الخريطة والسجل لسا تجريبية.
- **لوحة المدرسة:** بيانات تجريبية (`MockData`)، ما عدا التنبيهات: «طفل داخل الحافلة» اليوم من `/events` الحقيقية بأسماء `/data/students`.
- **قناة `/trip` القديمة:** كانت تنبيهاتها (`seat_not_confirmed` و`seat_occupied_after_trip`) بدون `studentId`، فتظهر باسم تجريبي «سارة». شلناها، وصارت «يحتاج انتباهك» تجي من أحداث `childLeftOnBus` الحقيقية. `/trip` الحين للموقع (الخريطة) وعلامة الغياب بس، وكود القطع الحقيقية القديم (`ESP32/RehlaAmena`) لسا يكتب `alert` لكن التطبيق ما يقراه.
- **الوضع الداكن:** التطبيق مثبّت على الفاتح لأن التصميم ما فيه ألوان داكنة.
- **Wokwi:** يمثّل قارئ UHF بأزرار، لأن المحاكي ما فيه قارئ UHF.

---

## ٩. ملاحظات

- **الوضع الداكن:** التطبيق مثبّت على المظهر الفاتح (`UIUserInterfaceStyle = Light` في إعدادات الـ Target)، لأن تصميم Sketch ألوانه ثابتة للوضع الفاتح. بدون هذا الإعداد، أي نص بدون لون صريح يصير أبيض على الخلفيات البيضاء الثابتة. ونص الحقول وعناوينها بلون ثابت `textPrimary` (`inputTextStyle()`). لو تبين وضع داكن حقيقي، يحتاج تصميم ألوان داكنة للهوية أول.
- ‏`isLive` في `LiveTripViewModel` غير مستخدم في الشاشات حاليًا، وتُرك عمدًا لاستخدامه لاحقًا مع حساسات ESP32.
- الأرقام داخل الـ Views (المسافات والأحجام وزوايا الحواف) قيم تصميم مأخوذة من ملف Sketch، فبقيت في مكانها جنب الشاشة اللي تستخدمها.
- ‏`MapScreen` يستخدم `CLLocationCoordinate2D` لأن مكتبة MapKit تطلبه. التحويل من `Coordinate` يصير داخل الشاشة فقط، وما فيه أي منطق GPS في الـ Views.
- الأزرار المؤقتة «وضع الباص» و«إعادة رحلة حقيقية» في `WelcomeView` لازم تنحذف قبل نسخة المتجر. صفحة «محاكاة الأحداث» تظهر في نسخة Debug بس (`#if DEBUG`)، فما تنبني في Release.
- هوية ولي الأمر الحالي (`MockData.currentParentId = parent_01`) ثابتة لين يصير عندنا تسجيل دخول حقيقي.
