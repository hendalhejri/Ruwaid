# معمارية تطبيق «رحلة آمنة» (RehlaAmena)

يتابع التطبيق رحلة الطالب في الباص المدرسي لحظة بلحظة. حساسات ESP32 (بطاقة الركوب وحساس الوزن) وموقع الـ GPS ترسل البيانات إلى Firebase Realtime Database، والتطبيق يعرضها لولي الأمر وللمدرسة.

بُني التطبيق بـ **SwiftUI** على نمط **MVVM (Model – View – ViewModel)**، وطُبّقت فيه مبادئ **Clean Code**.

---

### الصورة الكاملة: من نقطة التفتيش إلى التنبيه

```
 نقطة تفتيش: باب الباص (busDoor) أو بوابة المدرسة (schoolGate)
 ┌──────────── ESP32 / Wokwi ─────────────────────────────────────────┐
 │ هوائي UHF خارجي + داخلي → الترتيب يحدد in / out (لكل طالب لحاله)    │
 │ حساس وزن المقاعد (مجموع، بدون تخصيص) + زر «إنهاء الرحلة»            │
 └──────────────────────────────┬─────────────────────────────────────┘
                                │ HTTPS REST
                                │ POST /checkpoints {studentId, checkpoint, direction, busId, schoolId, timestamp}
                                │ POST /events {anomaly | childLeftOnBus} · PATCH /busState/{bus} {seatWeightKg}
                                ▼
 ┌─────────────────────── Firebase Realtime Database ──────────────────────┐
 │ /checkpoints  /events  /absences  /busState  /data/{students, parents,   │
 │                                      drivers, buses, stops, schools}     │
 └───────┬───────────────────────────┬────────────────────────┬────────────┘
         │ كل ٣ ثواني                 │                        │
         ▼                            ▼                        ▼
 ┌─ ولي الأمر ──────────┐  ┌─ السائق ───────────────┐  ┌─ المدرسة ──────────────┐
 │ أطفاله فقط: الخط     │  │ حافلته اليوم: مكان كل  │  │ كل الطلاب ومكانهم،     │
 │ الزمني والتنبيهات     │  │ طالب، الطفل المنسي،    │  │ نزلوا وما دخلوا،       │
 │                      │  │ القراءات غير المتوقعة   │  │ التصعيد                 │
 └──────────┬───────────┘  └───────────┬────────────┘  └───────────┬────────────┘
            │  StudentLocationResolver يستنتج المكان من سلسلة المرور اليوم         │
            │  CheckpointAlertPolicy يحسب المهل، و DerivedAlertWriter يكتبها مرة وحدة │
            └────────────────────────────┬───────────────────────────────────┘
                                         ▼
                 NotificationSending: بانر + صوت · العاجل .timeSensitive · شاشة حمراء للسائق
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
│   ├── Checkpoint.swift      CheckpointKind, PassDirection, CheckpointPass (مرور من /checkpoints)
│   ├── StudentLocation.swift home/onBus/offBus/atSchool/offSchool + الانتقالات
│   ├── AntennaRead.swift     قراءة هوائي UHF + مرور مكتشف
│   ├── BusState.swift        وزن المقاعد الحي من /busState
│   ├── TripEventRecord.swift TripEventType + حدث من /events
│   ├── StudentProfile.swift  طالب من /data/students
│   ├── AppNotification.swift تنبيه جاهز (ما يعرف محلي ولا Push)
│   ├── UIModels.swift        UserRole, TripStepInfo
│   └── MockData.swift        بيانات تجريبية مؤقتة
│
├── Services/            كل تواصل مع العالم الخارجي، وكل Service خلفه protocol
│   ├── FirebaseClient.swift        protocol FirebaseRequesting (طلبات REST المشتركة)
│   ├── FirebaseTripService.swift   protocol TripRemoteService
│   ├── StudentLocationResolver.swift  يستنتج المكان من سلسلة المرور (الانتقالات الستة)
│   ├── PassDirectionDetector.swift    in/out من ترتيب الهوائيين لكل طالب
│   ├── CheckpointAlertPolicy.swift    المهل والتصعيد ومين يستقبل
│   ├── TripEndInspector.swift         مين منسي لما تنتهي الرحلة (قاعدة بحتة)
│   ├── TripEndService.swift           protocol TripEnding: يفحص ويكتب childLeftOnBus (زر السائق + المحاكاة)
│   ├── DemoDayResetService.swift      protocol DemoDayResetting: «بدء يوم جديد» (Debug فقط)
│   ├── FirebaseCheckpointService.swift protocol CheckpointLog (/checkpoints)
│   ├── FirebaseBusStateService.swift  protocol BusStateRepository (/busState)
│   ├── CheckpointRecorder.swift       يسجّل المرور ويتحقق (anomaly)
│   ├── DerivedAlertWriter.swift       يكتب التنبيهات المستحقة مرة وحدة (كتابة مشروطة)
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
│   ├── SchoolDashboardViewModel.swift   لوحة المدرسة: كل الطلاب ومكانهم والتنبيهات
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

RehlaAmenaTests/         اختبارات XCTest (١١٣ اختبار)
├── TestDoubles.swift         Firebase وهمي + تنبيهات وسجل وهميين
├── BusAssignmentResolverTests.swift · DriverEventFilteringTests.swift
├── ParentNotificationFilteringTests.swift · ServiceFilteringTests.swift · FamilyViewModelTests.swift
└── CheckpointLogicTests.swift · CheckpointServicesTests.swift · SchoolDashboardViewModelTests.swift · DemoDayResetTests.swift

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

### المسار الأول: ولي الأمر يشوف مكان طفله (قراءة)

```
 ┌──────────────┐ POST /checkpoints  ┌──────────────────────┐
 │ ESP32 (قارئ  │ ─────────────────▶ │  Firebase Realtime   │
 │ نقطة تفتيش)  │                    │      Database        │
 └──────────────┘                    └──────────┬───────────┘
                                                │ GET /checkpoints + /events + /absences كل ٣ ثواني
                                                ▼
                                    ┌───────────────────────────┐
                                    │ FirebaseCheckpointService  │  Services
                                    │ FamilyService · Events ... │
                                    └──────────┬────────────────┘
                                               ▼
                                    ┌───────────────────────────┐
                                    │      FamilyViewModel       │  ViewModels
                                    │ StudentLocationResolver ←  │  (المكان والخط الزمني)
                                    │ CheckpointAlertPolicy   ←  │  (يكتب المهل المستحقة)
                                    └──────────┬────────────────┘
                                               │ @EnvironmentObject
                         ┌─────────────────────┼───────────────────────┐
                         ▼                     ▼                       ▼
                     HomeView           ChildProfileView        NotificationsView   Views
```

1. ‏`ParentTabView` ينشئ نسخة وحدة من `FamilyViewModel`، ويشغّل `start()` داخل `.task`.
2. كل ٣ ثواني يقرأ أطفال `parent_01` ومرورهم وتنبيهاتهم وغيابهم.
3. ‏`StudentLocationResolver` يعيد تشغيل مرور كل طفل اليوم، فيطلع مكانه الحالي وانتقالاته.
4. الشاشات ما تحسب شي. تقرأ قيم جاهزة مثل `family.steps(ofChild:)` و`family.homeAlert`.
5. ‏`NotificationsViewModel` (منفصل) يطلّع التنبيهات المحلية للمرورات والأحداث الجديدة بس.

### المسار الثاني: وضع الباص (كتابة)

```
 GPS الجوال ─▶ LocationService ─▶ BusModeViewModel ─▶ FirebaseTripService ─▶ Firebase /trip
 (CLLocation)   (LocationReading)   (كل ٣ ثواني)       (PATCH lat,lng,...)         │
                                                                                   ▼
                                                     ولي الأمر يشوف الباص يتحرك على الخريطة
```

وإعادة الرحلة الحقيقية تمشي بنفس الطريقة، بس المصدر هو `TripFileLoader` (ملف CSV من بيانات Geolife) بدل الـ GPS.

### لماذا ViewModel مشترك لكل دور؟

بيانات الدور تعرضها أكثر من شاشة في نفس الوقت. لو كان لكل شاشة نسخة خاصة، بيصير عندنا أكثر من طلب لـ Firebase كل ٣ ثواني، وممكن تختلف الحالة بين الشاشات. عشان كذا لكل دور مصدر حقيقة واحد (Single Source of Truth) يتوزع عن طريق `@EnvironmentObject`:
- ولي الأمر: **`FamilyViewModel`** (و`LiveTripViewModel` لموقع الحافلة في الخريطة).
- السائق: **`DriverSessionViewModel`**.
- المدرسة: **`SchoolDashboardViewModel`**.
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
وأنواع الأحداث صارت enum بدل نصوص (نفس القيم حرفيًا في Firebase):
```swift
enum TripEventType: String, Codable, CaseIterable {
    case childLeftOnBus, busApproaching, childLeftOnBusEscalated, anomaly, missedSchoolEntry, missedBusBoarding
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

## ٤. نقاط التفتيش (Checkpoints) والتنبيهات

### لماذا نقاط التفتيش؟

الفكرة الأولى كانت «حالة رحلة» وحدة في `/trip` (ركب، جلس، وصل) لطالب واحد ومقعد مخصص. ما تتوسع: ما فيها هوية طالب، وما تعرف وين الطالب بين الباص والمدرسة. ونقاط التفتيش تحل هذا:
- **الطالب ما يسوي شي:** قارئ UHF يقرأ بطاقته من الشنطة وهو يمر.
- **كل مرور سجل مستقل** في `/checkpoints/{autoId}` = `{studentId, checkpoint, direction, busId, schoolId, timestamp}`، فعندنا تاريخ كامل نقدر نراجعه ونعيد حسابه.
- **مكان الطالب يُستنتج** من آخر مرور صحيح، فما نحتاج نخزن الحالة كمصدر حقيقة.
- **الفجوة بين الباص والمدرسة صارت مرئية:** «نزل من الباص ولم يدخل المدرسة» كانت مستحيلة في الفكرة القديمة.

### تحديد الاتجاه بالهوائيين (`PassDirectionDetector`)

```
 خارج ─── [هوائي خارجي] ─── الباب ─── [هوائي داخلي] ─── داخل
 خارجي ثم داخلي خلال ٤ ثواني = in      داخلي ثم خارجي = out      (Wokwi: ١٠ ثواني للضغط اليدوي)
```
القراءات تتجمع **لكل طالب لحاله** (حسب بطاقته)، فلو مر طالبين مع بعض، حتى باتجاهين، كل واحد ينحسب صح. والهوائي الثاني بعد النافذة = مرور غير مكتمل ويتجاهل. مغطى باختبارات `CheckpointLogicTests`.

### استنتاج المكان (`StudentLocationResolver`)

كل يوم يبدأ والطالب `home`، ونعيد تشغيل مروره اليوم بالترتيب. **جدول الانتقالات الوحيد، ستة انتقالات بس**:

```
ذهاب:  home → (busDoor in) onBus → (busDoor out) offBus → (schoolGate in) atSchool
عودة:  atSchool → (schoolGate out) offSchool → (busDoor in) onBusReturn → (busDoor out) home
```

| الرحلة | من | النقطة | الاتجاه | إلى | النص |
|---|---|---|---|---|---|
| ذهاب | `home` | باب الباص | in | `onBus` | في الباص · ذهاب |
| ذهاب | `onBus` | باب الباص | out | `offBus` | نزل من الباص |
| ذهاب | `offBus` | بوابة المدرسة | in | `atSchool` | في المدرسة |
| عودة | `atSchool` | بوابة المدرسة | out | `offSchool` | طلع من المدرسة · بانتظار الباص |
| عودة | `offSchool` | باب الباص | in | `onBusReturn` | في الباص · عودة |
| عودة | `onBusReturn` | باب الباص | out | `home` | وصل البيت |

أي مرور غير هذي الست = **`anomaly` في الطرفين**: الحالة ما تتغير، وينكتب حدث للسائق والمدرسة «قراءة غير متوقعة لـ [الاسم] عند [النقطة]». مثال: `offBus` + `busDoor in` قراءة غير متوقعة، لأن الطالب لازم يدخل المدرسة أول قبل ما يركب للعودة. والمرور الخام نفسه ينحفظ دائمًا، فما نخسر بيانات حساس.

> ⚠️ **الجدول مكتوب في مكانين ولازم يتطابقون حرفيًا:** `StudentLocationResolver.transitions` في التطبيق، و`TRANSITIONS` في `ESP32/Wokwi/sketch.ino`. وفي كل واحد تعليق يذكّر بهذا. الاختبار `CheckpointLogicTests.testTransitionTableCoversEveryCell` يمر على **كل الـ ٢٤ خانة** (٦ أماكن × نقطتين × اتجاهين)، المسموح والممنوع، بجدول متوقع مكتوب مستقل عن الكود.

**رحلة الذهاب أو العودة؟** تبدأ رحلة العودة لما يطلع الطالب من المدرسة (`offSchool`). بعدها بطاقة ولي الأمر تكتب «رحلة العودة»، والخط الزمني يتبدّل إلى 🏫 طلع من المدرسة ← 🚌 ركب ← 🏠 وصل البيت.

### ليش المقاعد بدون تخصيص؟

ما فيه مقعد مخصص لأحد، والحساس يقيس **هل فيه وزن على المقاعد** (مجموع) بس. الهوية تجي من نقاط التفتيش، والوزن طبقة أمان ثانية تكشف طفل ما انقرت بطاقته (ضايعة أو ما مر من القارئ). عشان كذا انشالت خطوة «تأكيد الجلوس» ورقم المقعد من الواجهة والبيانات.

### سلسلة التصعيد (الطفل المنسي)

```
 السائق يضغط «إنهاء الرحلة»
   └─ طالب حالته onBus؟ ─── نعم → childLeftOnBus(studentId) ─┐
   └─ وزن ≥ ١٠ كجم بدون طالب؟ ─ نعم → childLeftOnBus(unknown) ─┤
                                                             ▼
                          السائق فقط: شاشة حمراء + «تحققت من الحافلة»
                              │                                   │
       ضغط «تحققت» والوزن < الحد → resolvedAt (انتهى)     ما تحقق خلال دقيقتين (Debug: ٥٠ ث)
       ضغط «تحققت» والوزن ≥ الحد → يبقى مفتوح                      ▼
                                         childLeftOnBusEscalated  /events/{id}_escalated
                                           طالب معروف → المدرسة + ولي أمره
                                           وزن بدون طالب → المدرسة فقط
```

**مين يضغط «إنهاء الرحلة»؟** ثلاث أماكن، وكلها نفس القاعدة (`TripEndInspector`):
- **زر في رئيسية السائق**، يمر عبر `TripEndService` وبعده دورة فورية، فالشاشة الحمراء تطلع مباشرة.
- **زر ESP32 / Wokwi** (`checkEndTripButton`).
- **صفحة المحاكاة**، ونفس `TripEndService`.

### المهل الثانية

| الحالة | المهلة (Debug) | التنبيه | يوصل لـ |
|---|---|---|---|
| `offBus` ولم يمر `schoolGate in` | ١٠ دقائق (Debug: ٥٠ ث) | «نزل [الاسم] من الباص ولم يدخل المدرسة» | ولي الأمر + المدرسة |
| `offSchool` ولم يمر `busDoor in` | ١٠ دقائق (Debug: ٥٠ ث) | «طلع [الاسم] من المدرسة ولم يركب الباص» | ولي الأمر + المدرسة |

المهل في `Config.Checkpoints`، وأقصر في Debug عشان العرض. وصفحة المحاكاة فيها «تجاوز المهلة الآن».

### مين يستقبل (`CheckpointAlertPolicy.audience`)

| الحدث | السائق | ولي الأمر | المدرسة |
|---|:-:|:-:|:-:|
| مرور صحيح (ركب، نزل، دخل، طلع، وصل البيت) | المكان في القائمة | ✓ لأطفاله | المكان في اللوحة |
| `anomaly` | ✓ | — | ✓ |
| `childLeftOnBus` | ✓ (أول) | — | — |
| `childLeftOnBusEscalated` | — | ✓ لو الطالب معروف | ✓ |
| `missedSchoolEntry` / `missedBusBoarding` | — | ✓ | ✓ |
| `lateSchoolEntry` / `lateBusBoarding` (✅ وصل متأخر) | — | ✓ | ✓ |

### الوصول بعد تنبيه المهلة

المرور نفسه عادي (`offBus` ← بوابة in ← `atSchool`)، فالحالة تتغير في ESP32 والتطبيق بدون أي استثناء. وبعدها `CheckpointAlertPolicy.lateResolutions` يلقى تنبيه مهلة ما انحل والانتقال اللي بعد سببه مباشرة هو الدخول (أو ركوب باص العودة لـ `missedBusBoarding`)، فيكتب `DerivedAlertWriter`:

```
/events/{missedId}_resolved: { type: lateSchoolEntry, studentId, busId, causeEventId: {missedId}, lateMinutes, timestamp }   (createIfAbsent: مرة وحدة)
/events/{missedId}:          { …, resolvedAt }                                                                                (تم الحل)
```

‏`lateMinutes` = من النزول (أو الخروج من المدرسة) لين المرور المتأخر، وأقل شي دقيقة. التنبيه المحلول (`resolvedAt`، أو فيه تنبيه وصول يشير له) يختفي من «يحتاج انتباهك» عند ولي الأمر والمدرسة، ويظهر في قائمة ولي الأمر بـ «✅ تم الحل».

### مزامنة ESP32 مع التطبيق

اللي يكتب الحالة (`CheckpointRecorder` في التطبيق، و`updateStudentStatus` في ESP32) يكتب معها يومها:

```
/data/students/{id}: { status: "onBusReturn", statusDay: "2026-12-01" }
```

‏`status` يحمل الرحلة نفسها (`onBus` للذهاب و`onBusReturn` للعودة)، فما نحتاج حقل ثاني يحدد الاتجاه.

**ESP32 يقرأ الحالة عند التشغيل بس** (`syncStudentsFromFirebase`) ويخزنها، ويحدّثها بعد كل مرور انكتب بنجاح. جرّبنا القراءة قبل كل مرور، بس طلب الشبكة كان يأخر الحساسات لين تخلص مهلة الهوائيين، فشلناها. فلو حرّكتي طالب من صفحة المحاكاة في التطبيق وWokwi شغّال، أعيدي تشغيل Wokwi عشان يتزامن. حالة اليوم تبقى زي ما هي، وحالة يوم سابق تعتبر `home`. والتاريخ يجي من NTP بتوقيت السعودية. ومع هذا، المرجع دائمًا `/checkpoints`، و`status` نسخة للعرض والمزامنة بس.

### «بدء يوم جديد» (للعرض)

‏`DemoDayResetService` يمسح البيانات التشغيلية بس (`/checkpoints` و`/events` و`/busState`)، ويرجّع `status` كل الطلاب `home`، بعد رسالة تأكيد. ما يلمس `/data` ولا `/absences` ولا `/trip`. الكود كله داخل `#if DEBUG`، فما فيه كود مسح في نسخة المتجر.

### مين يحسب المهل بدون خادم؟

ما عندنا Cloud Functions، فكل تطبيق مفتوح (ولي الأمر لأطفاله، والسائق لحافلته، والمدرسة للكل) يشغّل `CheckpointAlertPolicy` كل ٣ ثواني، ويكتب اللي حان وقته عن طريق `DerivedAlertWriter`. التنبيه له **مفتاح ثابت** (مثل `missedSchoolEntry_{passId}` و`{eventId}_escalated`)، والكتابة **مشروطة**: `PUT` مع `if-match: null_etag` تنجح بس لو المسار فاضي، وغير كذا Firebase يرد **412**. فلو لاحظ نفس الشي ثلاث أجهزة، ينكتب مرة وحدة بالضبط. جربناه على قاعدة البيانات الحقيقية: 200 ثم 412.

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
3. **الخادم:** Cloud Functions تسمع على `/checkpoints` و`/events`، وتطبّق نفس `StudentLocationResolver` و`CheckpointAlertPolicy`: تحسب المهل بجدولة (Scheduled Function كل دقيقة) بدل التطبيقات، وترسل لكل جهة حسب `audience`. هذا يحل أكبر حد في النموذج: التصعيد يصير حتى لو ما فيه تطبيق مفتوح.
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

كل البيانات في `/data` (سائقين، حافلات، طلاب، أولياء أمور، محطات، مدارس) مخترعة ولا تخص أشخاص حقيقيين، ومرفوعة يدويًا في Firebase، والتطبيق يقراها كما هي وما يكتب فيها. الكتابات الوحيدة: `/events` و`/absences` و`/data/students/{id}/status` (من ESP32) و`/data/buses/{id}/substitute` (من شاشة المحاكاة كإدارة المدرسة).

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

1. ادخلي بـ **1001** ← حافلة أ ب ح 1001 و١١ طالب.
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
| **ولي الأمر** | مرور أطفاله وخطهم الزمني، و«نزل وما دخل / طلع وما ركب»، والتصعيد لطفله | أطفال غيره، والقراءات غير المتوقعة، والطفل المنسي قبل التصعيد | `NotificationsViewModel` + `CheckpointAlertPolicy.audience` |
| **السائق الأساسي** | طلاب حافلته اليوم ومكانهم، وأولياء أمورهم وأرقامهم، وغيابهم، والطفل المنسي والقراءات غير المتوقعة لحافلته | باقي الحافلات. ولو فيه بديل مكانه اليوم: **لا شيء** | `BusAssignmentResolver` ← `students(onBus:)` و`fetchAbsenceUpdate(forBus:)` وفلترة الأحداث |
| **السائق البديل** | الحافلة المكلّف فيها فقط، وفي فترة التكليف فقط، وتنبيهاتها من بداية تكليفه | تاريخ الحافلة قبل تكليفه، وأي حافلة ثانية | نفس الشي + `isWithinAssignment` |
| **المدرسة** | كل الطلاب ومكانهم، واللي نزلوا وما دخلوا، والتصعيد والقراءات غير المتوقعة | الطفل المنسي قبل التصعيد (السائق أول) | `SchoolDashboardViewModel` |
| **إدارة المدرسة** (نموذج: صفحة المحاكاة) | تكليف وإلغاء السائق البديل | — | تظهر في Debug فقط |

مثال: لما ينكلّف بديل، السائق الأساسي **يفقد** صلاحية حافلته خلال ٣ ثواني، حتى لو التطبيق مفتوح، لأن التكليف ينفحص كل دورة. كل هذا مغطى باختبارات `DriverEventFilteringTests`.

---

## ٧-ب. اللغتين: العربي (الافتراضي) والإنجليزي

- **النصوص:** `Localizable.xcstrings` (المصدر عربي). `Text("...")` يترجم تلقائيًا حسب `\.locale`، والنصوص اللي تنبني كـ String في الـ ViewModels والخدمات (الإشعارات، التنبيهات، الأخطاء، `GenderedWords`، الحالات) تمر على `L10n.tr(...)` اللي يقرأ من ملف اللغة المختارة. العربي يطلع حرفيًا مثل قبل الترجمة.
- **الاختيار:** `AppLanguage` محفوظ بـ `@AppStorage("appLanguage")`. `RootView` (مو `RehlaAmenaApp`) يطبّق الـ locale والاتجاه ويعيد بناء الشاشات كلها بـ `.id(language)` عند التبديل: الـ `App` ما كان يعيد رسم نفسه لما تتغير القيمة، فكانت الشاشات تنبني من جديد بالاتجاه واللغة القديمة (خليط). حالة الدخول والتبويب الحالي في `RootViewModel` اللي يملكه `RehlaAmenaApp`، فالتبديل ما يطلّع المستخدم ولا يغيّر تبويبه.
- **ما ينحفظ نص مترجم:** أي نص يتبع اللغة يُحسب وقت العرض (مثل `static var` لمراحل الخط الزمني، والأخطاء تنحفظ كـ `Error` وتترجم وقت العرض) — `static let` كانت تحفظ لغة أول استخدام.
- **زر الرجوع:** `.toolbarRole(.editor)` يخليه سهم بدون كلمة، لأن كلمة iOS (Back) تتبع لغة الجوال مو لغة التطبيق. الصف «اللغة / Language» في إعدادات الأدوار الثلاثة، وزر 🌐 في شاشة الترحيب.
- **الأسماء واللوحات من Firebase:** حقول اختيارية `nameEn` (الطلاب وأولياء الأمور والسائقين والمدارس ونقاط الركوب/الأحياء) و`plateEn` (الحافلات). دالة وحدة `L10n.display(arabic:english:)` ترجع الإنجليزي لما اللغة en والحقل فيه قيمة، وإلا العربي. الموديلات تعرضها كـ `displayName` / `displayPlate`، وتستخدمها كل الشاشات والإشعارات والتنبيهات والسجل، وحرف الأفاتار ياخذ أول حرف من الاسم المعروض. البيانات اللي تنكتب في Firebase (مثل اسم المرسل في رسائل القائد) تبقى بالاسم العربي كما هو.
- **اللوحات:** بحروف اللوحات السعودية (أ ب ح 1001 ↔ A B J 1001).
- **التحية:** `TimeGreeting`: «صباح الخير / Good morning» قبل ١٢ الظهر، و«مساء الخير / Good evening» بعدها.
- **الأرقام والتواريخ:** `.arabic` يرجع أرقام عربية بس لما اللغة عربي.
- **الاختبارات:** `ArabicBaselineObserver` (NSPrincipalClass لحزمة الاختبارات) يرجّع اللغة عربي قبل كل اختبار، فالاختبارات ما تتأثر باللغة المحفوظة في المحاكي.

## ٨. حدود النموذج الأولي

- **قواعد Firebase مفتوحة (Security Rules):** أي أحد عنده الرابط يقدر يقرأ ويكتب، وهذا مقبول هنا **لأن كل البيانات مخترعة ولا تخص أشخاص حقيقيين**. الصلاحيات أعلاه تنطبّق داخل التطبيق. في المنتج الحقيقي لازم:
  1. **Firebase Auth** لتسجيل دخول حقيقي (ولي أمر، وسائق، وإدارة).
  2. **Security Rules** تطبّق نفس القواعد على الخادم، مثلًا السائق ما يقرأ `/data/students/{id}` إلا لو `busId` = حافلته المكلّف فيها اليوم.
  3. نقل الكتابة على `/events` لحساب جهاز ESP32 خاص.
- **المهل يحسبها أي تطبيق مفتوح:** لو ما فيه ولا تطبيق مفتوح وقت انتهاء المهلة، التصعيد يتأخر لين ينفتح واحد. الحل الحقيقي Scheduled Cloud Function.
- **مزامنة ESP32 عند التشغيل بس:** ما يقرأ وقت المرور (عشان الحساسات)، فلو تغيّرت حالة طالب من التطبيق وWokwi شغّال، ما يدري لين يعاد تشغيله.
- **مهلة الهوائيين في Wokwi ١٠ ثواني** (والبطاقة ٢٠ ثانية) عشان الضغط اليدوي. القارئ الحقيقي والتطبيق ٤ ثواني.
- **تنبيه الوصول المتأخر يكتبه تطبيق مفتوح** (ولي الأمر أو المدرسة)، زي المهل والتصعيد، لأن ما عندنا خادم. والتطبيق دائمًا يستنتج من `/checkpoints` كاملة، فهو المرجع.
- **قارئ UHF واحد لكل نقطة بهوائيين:** لو طالب ما انقرت بطاقته (ضايعة أو مغطاة)، ما ينسجل مروره. حساس الوزن يغطي جزء من هذا للطفل المنسي بس.
- **حساس الوزن مجموع:** يعرف إن فيه أحد، ما يعرف مين ولا وين.
- **هوية المستخدم تجريبية:** ولي الأمر ثابت `parent_01`، والسائق يدخل برمز بدون كلمة مرور.
- **التنبيهات محلية:** توصل والتطبيق مفتوح أو في الخلفية لفترة قصيرة بس (شوفي «خطة الترقية إلى Push» فوق).
- **بيانات Geolife:** رحلة «إعادة رحلة حقيقية» مأخوذة من بيانات **Geolife (Microsoft Research) في بكين**، **للاختبار فقط**، عشان نجرب الخريطة بحركة GPS حقيقية. ما تمثل مسارات الرياض.
- **شاشات ولي الأمر:** أطفال `parent_01` الحقيقيين من `/data`، والحالة والخط الزمني من `/checkpoints`، والأفعال حسب جنس الطفل. الخريطة والسجل لسا تجريبية.
- **لوحة المدرسة:** حقيقية (طلاب، مكان، تنبيهات). اسم المدرسة ورمزها في الإعدادات تجريبيين، واللوحة تعرض كل المدارس.
- **قناة `/trip` القديمة:** التطبيق يقرأ منها موقع الحافلة للخريطة بس، ويتجاهل باقي حقولها (boarded و seated و alert...). وكود القطع القديم `ESP32/RehlaAmena` لسا يكتب فيها.
- **الوضع الداكن:** التطبيق مثبّت على الفاتح لأن التصميم ما فيه ألوان داكنة.
- **Wokwi:** يمثّل قارئ UHF بأزرار، لأن المحاكي ما فيه قارئ UHF.

---

## ٩. استخدام بيانات Kaggle (Geolife)

مو مجرد شاشة تجريبية: أرقام ETA وتنبيه التأخير في التطبيق مبنية فعليًا على تحليل إحصائي حقيقي لبيانات GPS حقيقية، ومسار الحافلة المعروض مسار حقيقي مسجَّل، مو مسار مرسوم يدويًا.

### المصدر والترخيص

- **المصدر:** Microsoft Research Asia — **Geolife GPS Trajectories (v1.3)**، ١٨٢ مستخدم في بكين على مدى أكثر من خمس سنوات، ٦٩ منهم وسموا رحلاتهم بوسيلة النقل (مشي، باص، سيارة...). نفس المجموعة متوفرة أيضًا على Kaggle كمرآة لنفس البيانات.
- **الترخيص:** Microsoft Research License Agreement (**MSR-LA — Non-Commercial Use Only**). يسمح بالاستخدام للتدريس والبحث الأكاديمي والعرض الشخصي **بدون توزيع البيانات أو أي عمل مشتق منها بأي شكل**. لهذا:
  - الرحلات الـ ٣٤ الخام (`bus_trip_*.csv`, `bus_trips_summary.csv`) تُكتب محليًا في `scripts/data/` **ولا تُرفع لـ git** (مستبعدة في `.gitignore`).
  - الملف الوحيد المحفوظ والمستخدم فعليًا من التطبيق هو `Resources/geolife_stats.json`: إحصاءات مجمّعة (متوسط، وسيط، نسبة مئوية...) لا بيانات GPS خام، فما تندرج تحت قيد "التوزيع".
  - `demo_bus_trip.csv` (مسار واحد مُعاد تشغيله في «وضع الباص») موجود من قبل هذا التحليل لغرض العرض والاختبار الأكاديمي البحت؛ لو صار المستودع عامًا لازم يُعاد النظر في وجوده بما يوافق MSR-LA.
- **المراجع الثلاثة المطلوبة** (من الدليل الرسمي للبيانات، قسم Paper Citation):
  1. Yu Zheng, Lizhu Zhang, Xing Xie, Wei-Ying Ma. *Mining interesting locations and travel sequences from GPS trajectories*. WWW 2009, Madrid, Spain. ACM Press: 791–800.
  2. Yu Zheng, Quannan Li, Yukun Chen, Xing Xie, Wei-Ying Ma. *Understanding Mobility Based on GPS Data*. UbiComp 2008, Seoul, Korea. ACM Press: 312–321.
  3. Yu Zheng, Xing Xie, Wei-Ying Ma. *GeoLife: A Collaborative Social Networking Service among User, location and trajectory*. IEEE Data Engineering Bulletin, 33(2), 2010, pp. 32–40.

### طريقة التنظيف (`scripts/analyze_geolife.py`)

1. لكل مستخدم عنده `labels.txt`: نقرأ المقاطع اللي وسيلتها `bus` (٢٨٥٣ مقطع مرشّح عبر ٦٩ مستخدم).
2. نحمّل نقاط GPS الخام لنفس المستخدم من ملفات `.plt`، ونقتطع النقاط اللي وقتها داخل نافذة كل مقطع (`bisect` على الوقت).
3. نحسب لكل مقطع: المسافة (مجموع Haversine بين كل نقطتين متتاليتين)، المدة (من أول نقطة لآخر نقطة فعليًا وصلت)، متوسط السرعة = المسافة ÷ المدة، ووقت التوقف (مجموع الفترات اللي سرعتها اللحظية < ١ كم/س).
4. **نستبعد رحلات الطرق السريعة:** متوسط سرعة > ٥٠ كم/س أو مسافة > ٤٠ كم — مو تمثيل واقعي لرحلة باص داخل الحي.
5. **نستبعد المقاطع الضعيفة:** أقل من ٥٠ نقطة GPS أو أقل من ٢٠ دقيقة — عشان نضمن تقدير سرعة يُعتمد عليه، مو إشارة قصيرة/تسجيل متقطع.
6. من الـ ٩٦٢ مقطع اللي عدّت كل الفلاتر، نختار **رحلة واحدة (الأطول) لكل مستخدم** — عشان ما يسيطر مستخدم واحد كرر نفس الرحلة يوميًا على العينة. النتيجة: **٣٤ رحلة باص حقيقية**، واحدة لكل مستخدم ساهم.
7. نحسب الإحصاءات النهائية على هذي الـ ٣٤ فقط، ونكتبها في `geolife_stats.json`، ونرسم ٣ رسوم (`docs/charts/`): توزيع السرعة، توزيع المدة (مع خط النسبة ٩٠)، توزيع وقت التوقف.

### الأرقام المستخرجة (من الـ ٣٤ رحلة)

| الإحصاء | القيمة | وين تُستخدم |
|---|---|---|
| متوسط السرعة | ١٢.٧٠ كم/س | `Config.Geolife.averageSpeedKmh` → ETA |
| وسيط السرعة | ١٠.٩٤ كم/س | `Config.Geolife.medianSpeedKmh` (مرجعي) |
| النسبة المئوية ٩٠ لمدة الرحلة | ٢٣٠.٧٤ دقيقة | `Config.Geolife.p90DurationMinutes` → تنبيه «الحافلة متأخرة» |
| متوسط وقت التوقف | ٥٤.٢٩ دقيقة | `Config.Geolife.averageStopTimeMinutes` (مرجعي) |

### وين يستخدمها التطبيق

- **`Services/GeolifeStats.swift`** يقرأ `geolife_stats.json` من حزمة التطبيق وقت التشغيل (مرة وحدة)، و**`Config.Geolife`** يعرض كل رقم كخاصية محسوبة مع قيمة احتياطية مطابقة لنفس رقم الملف لو تعذّرت القراءة — كل قيمة معلّقة بتعليق «مصدره: Geolife».
- **ETA (`LiveTripViewModel+Parent.etaMinutes`):** المسافة المتبقية **على نفس مسار** `demo_bus_trip.csv` (أقرب نقطة لموقع الباص الحالي حتى آخر نقطة في المسار) ÷ `Config.Geolife.averageSpeedKmh` — تظهر في بطاقة «موقع الباص» (`BusLocationCard` و`TripSheet`).
- **تنبيه «الحافلة متأخرة» (`LiveTripViewModel+Parent.isBusDelayed`):** `true` لو تجاوزت مدة الرحلة الحالية (`elapsedTripMinutes`، تُرسل مع كل تحديث موقع) قيمة `Config.Geolife.p90DurationMinutes`.
- **مسار bus_1 ونقاط التوقف:** `demo_bus_trip.csv` (نفس الملف، رحلة Geolife حقيقية واحدة) هو مسار bus_1 المعروض. حدّدنا على نفس المسار ٣ نقاط (البداية/الثلث/الثلثين) وحدّثنا بها إحداثيات محطات bus_1 الحقيقية الثلاث: `stop_10` (محطة سلمان) = بداية المسار، `stop_02` = الثلث، `stop_01` (محطة دانة) = الثلثين — وحدّثنا إحداثية مدرسته (`school_1`) لتكون آخر نقطة في المسار. اخترنا `stop_10` كبداية عمدًا عشان تنبيه اقتراب الحافلة يطلع فورًا لما تبدأ «إعادة رحلة حقيقية» في العرض (موضّح بملاحظة في `/data/stops/_info`).
- **مسار ثاني للإعادة: الرياض.** شاشة «إعادة رحلة حقيقية» فيها اختيار المسار: «مسار مسجّل في الرياض (سيارة)» (الاختيار الافتراضي في الشاشة) أو «رحلة باص حقيقية — GeoLife (بكين)» (`riyadh_trip.csv`: تسجيل GPS حقيقي بسيارة، ٤٩٥ نقطة، ~٩ دقايق، ~٤.٣ كم).
  - الإعادة تكتب `routeId` (`geolife` / `riyadh`) مع الموقع في `/trip`، وجوال ولي الأمر يحسب المسافة المتبقية على نفس المسار (`ReplayRoute` و`LiveTripViewModel.routePoints`). الباص الحي يكتب `routeId: null` فيرجع الحساب لـ GeoLife.
  - تنبيه ٥٠٠ م: وقت مسار الرياض بس، إحداثية محطة دانة `stop_01` تتبدّل **داخل التطبيق** لنقطة الـ ٧٠٪ من طول المسار (`Config.TripReplay.Riyadh`). Firebase ما يتغيّر، فمسار GeoLife يبقى صحيح. مفتاح التنبيه له ذيل `_riyadh` عشان يطلع حتى لو انعرض GeoLife قبله بنفس اليوم. محطة سلمان `stop_10` تبقى على مسار GeoLife، فما يطلع له تنبيه اقتراب على مسار الرياض.
  - **الإحصائيات ما تتغيّر:** سرعة ETA ونسبة التأخير p90 تبقى من رحلات GeoLife الـ ٣٤ (`Config.Geolife`) مهما كان المسار.
- **تنبيه اقتراب الحافلة (`ProximityAlertPolicy`):** لما تقلّ المسافة بين موقع الباص الحالي وإحداثية محطة أحد الطلاب عن `Config.Proximity.approachRadiusMeters` (٥٠٠ متر — رقم ثابت من متطلبات الميزة، مو من البيانات)، يُكتب حدث `busApproaching` (مرة وحدة باليوم لكل طالب/محطة) عبر `DerivedAlertWriter.writeApproachAlerts`، ويوصل لولي الأمر بنفس مسار التنبيهات الموجود.

---

## ١٠. ملاحظات

- **الوضع الداكن:** التطبيق مثبّت على المظهر الفاتح (`UIUserInterfaceStyle = Light` في إعدادات الـ Target)، لأن تصميم Sketch ألوانه ثابتة للوضع الفاتح. بدون هذا الإعداد، أي نص بدون لون صريح يصير أبيض على الخلفيات البيضاء الثابتة. ونص الحقول وعناوينها بلون ثابت `textPrimary` (`inputTextStyle()`). لو تبين وضع داكن حقيقي، يحتاج تصميم ألوان داكنة للهوية أول.
- ‏`isLive` في `LiveTripViewModel` غير مستخدم في الشاشات حاليًا، وتُرك عمدًا لاستخدامه لاحقًا مع حساسات ESP32.
- الأرقام داخل الـ Views (المسافات والأحجام وزوايا الحواف) قيم تصميم مأخوذة من ملف Sketch، فبقيت في مكانها جنب الشاشة اللي تستخدمها.
- ‏`MapScreen` يستخدم `CLLocationCoordinate2D` لأن مكتبة MapKit تطلبه. التحويل من `Coordinate` يصير داخل الشاشة فقط، وما فيه أي منطق GPS في الـ Views.
- الأزرار المؤقتة «وضع الباص» و«إعادة رحلة حقيقية» في `WelcomeView` لازم تنحذف قبل نسخة المتجر. صفحة «محاكاة الأحداث» تظهر في نسخة Debug بس (`#if DEBUG`)، فما تنبني في Release.
- هوية ولي الأمر الحالي (`MockData.currentParentId = parent_01`) ثابتة لين يصير عندنا تسجيل دخول حقيقي.
