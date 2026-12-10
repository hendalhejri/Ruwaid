import XCTest                                         // إطار الاختبارات
import SwiftUI                                         // LayoutDirection (اتجاه الواجهة)
@testable import RehlaAmena

// اللغتين: العربي (الافتراضي) والإنجليزي — كل اختبار يرجّع اللغة زي ما كانت عشان باقي الاختبارات تشتغل على العربي
@MainActor
final class LanguageTests: XCTestCase {
    private var savedLanguage: String?                 // قيمة appLanguage قبل الاختبار

    override func setUp() async throws {
        savedLanguage = UserDefaults.standard.string(forKey: AppLanguage.storageKey)   // نحفظها
    }

    override func tearDown() async throws {
        if let savedLanguage {                         // نرجّعها كما كانت
            UserDefaults.standard.set(savedLanguage, forKey: AppLanguage.storageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: AppLanguage.storageKey)
        }
    }

    private func use(_ language: AppLanguage) {
        UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.storageKey)   // نفس اللي يكتبه @AppStorage
    }

    // MARK: - الاختيار

    func testDefaultLanguageIsArabicRightToLeft() {
        XCTAssertEqual(AppLanguage.from(storedValue: nil), .ar, "أول تشغيل (ما فيه قيمة) = عربي")
        XCTAssertEqual(AppLanguage.from(storedValue: "xx"), .ar, "قيمة غير معروفة = عربي")
        XCTAssertEqual(AppLanguage.from(storedValue: "en"), .en)
        XCTAssertEqual(AppLanguage.ar.layoutDirection, .rightToLeft)
        XCTAssertEqual(AppLanguage.en.layoutDirection, .leftToRight)
        use(.en)                                                                      // القيمة المحفوظة فعلًا تنقرى
        XCTAssertEqual(AppLanguage.current, .en)
    }

    // MARK: - التبديل يغيّر النص

    func testSwitchingLanguageChangesText() {
        use(.ar)
        XCTAssertEqual(StudentLocation.atSchool.status(isFemale: false, arrivedHomeToday: false).title, "في المدرسة")
        XCTAssertEqual(TripEventType.busApproaching.notificationMessage(childName: "سلمان"), "الحافلة على بعد دقائق من محطتك")
        use(.en)                                                                      // نفس الكود، اللغة تغيّرت
        XCTAssertEqual(StudentLocation.atSchool.status(isFemale: false, arrivedHomeToday: false).title, "At school")
        XCTAssertEqual(TripEventType.busApproaching.notificationMessage(childName: "Salman"), "The bus is a few minutes from your stop")
        XCTAssertEqual(L10n.tr(key: Config.Notifications.title), "Safe Trip", "عنوان الإشعار من Config يترجم")
    }

    // العربي يطلع حرفيًا مثل قبل الترجمة (بدون علامات الاتجاه المخفية حول الاسم)
    func testArabicTextIsUnchangedAfterLocalization() {
        use(.ar)
        let message = LocationTransition(passId: "p", checkpoint: .busDoor, direction: .in, from: .home, to: .onBus, timestamp: 0)
            .message(childName: "دانة", isFemale: true)
        XCTAssertEqual(message, "ركبت دانة الباص")
        XCTAssertFalse(message.unicodeScalars.contains { $0.value == 0x2068 || $0.value == 0x2069 }, "بدون علامات مخفية")
    }

    // الترتيب يتغيّر بالإنجليزي (الاسم قبل الفعل) والجمل المركّبة تطلع صح
    func testEnglishSentencesReorderArguments() {
        use(.en)
        XCTAssertEqual(TripEventType.missedSchoolEntry.notificationMessage(childName: "Dana", isFemale: true),
                       "Dana got off the bus but didn't enter the school")
        XCTAssertEqual(TripEventType.lateSchoolEntry.notificationMessage(childName: "Salman", lateMinutes: 3),
                       "✅ Salman arrived at school (3 min late)")
        XCTAssertEqual(StudentLocation.home.status(isFemale: true, arrivedHomeToday: true).title, "Arrived home")
    }

    // MARK: - إشعار "ركب" بالإنجليزي (المسار الحقيقي: Firebase وهمي → NotificationsViewModel → الإشعار المحلي)

    func testBoardedNotificationIsEnglishWhenLanguageIsEn() async {
        use(.en)
        let client = FakeFirebaseClient()
        let notifier = RecordingNotifier()
        client.responses["/data/students/student_02.json"] = #"{"name": "دانة العبدالله", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_01", "gender": "أنثى"}"#
        let viewModel = NotificationsViewModel(eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                               studentDirectory: FirebaseStudentService(client: client),
                                               notifier: notifier, errorLogger: RecordingLogger(), parentId: "parent_01",
                                               checkpointLog: FirebaseCheckpointService(client: client),
                                               passCursor: InMemoryCursorStore())
        await viewModel.processNewPasses()                                            // أول دورة: المؤشر يبدأ
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: Fixture.nowMilliseconds)   // دانة ركبت
        ])
        await viewModel.processNewPasses()
        XCTAssertEqual(notifier.sent.map(\.body), ["دانة العبدالله boarded the bus"], "الجملة إنجليزي، والاسم من Firebase ما يترجم")
        XCTAssertEqual(notifier.sent.first?.title, "Safe Trip")
    }

    // MARK: - الأرقام والتواريخ

    func testArabicNumbersOnlyInArabic() {
        use(.ar)
        XCTAssertEqual(12.arabic, "١٢", "العربي: أرقام عربية (نفس القديم)")
        use(.en)
        XCTAssertEqual(12.arabic, "12", ".arabic يرجع أرقام إنجليزية لما اللغة إنجليزي")
        let time = Date(timeIntervalSince1970: 0).arabicShortTime
        XCTAssertTrue(time.contains { $0.isASCII && $0.isNumber }, "الوقت بأرقام إنجليزية: \(time)")
        XCTAssertFalse(time.contains("ص") || time.contains("م"), "بدون ص/م العربية")
    }

    // MARK: - رأس شاشة الترحيب

    func testWelcomeHeaderFollowsLanguage() {
        use(.ar)
        XCTAssertEqual(WelcomeHeaderText.appName, "رويد")
        XCTAssertEqual(WelcomeHeaderText.subtitle, "رحلة آمنة من الباب إلى الباب")
        use(.en)                                                                      // نفس الشاشة بالإنجليزي
        XCTAssertEqual(WelcomeHeaderText.appName, "Ruwaid")
        XCTAssertEqual(WelcomeHeaderText.subtitle, "A safe journey, from door to door")
    }

    // اسم التطبيق تحت الأيقونة (InfoPlist.xcstrings) — يتبع لغة الجوال
    func testHomeScreenNameIsLocalizedInBothLanguages() throws {
        for (language, expected) in [("ar", "رويد"), ("en", "Ruwaid")] {
            let url = try XCTUnwrap(Bundle.main.url(forResource: "InfoPlist", withExtension: "strings", subdirectory: nil, localization: language),
                                    "InfoPlist.strings لـ \(language)")
            let strings = try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
            XCTAssertEqual(strings["CFBundleDisplayName"], expected)
        }
    }

    // MARK: - التبديل أثناء الاستخدام

    // مراحل الخط الزمني كانت static let: تنحفظ بلغة أول استخدام وتبقى بعد التبديل (خليط)
    func testTimelineTitlesFollowLanguageAfterSwitch() {
        let viewModel = FamilyViewModel(parentId: "parent_01",
                                        family: FamilyService(parents: FirebaseParentService(client: FakeFirebaseClient()),
                                                              students: FirebaseStudentService(client: FakeFirebaseClient())),
                                        parentDirectory: FirebaseParentService(client: FakeFirebaseClient()),
                                        placesDirectory: FirebasePlacesService(client: FakeFirebaseClient()),
                                        driverDirectory: FirebaseDriverService(client: FakeFirebaseClient()),
                                        assignmentResolver: BusAssignmentResolver(),
                                        eventFeed: FirebaseEventService(client: FakeFirebaseClient(), cursorStore: InMemoryCursorStore()),
                                        absenceRegistry: FirebaseAbsenceService(client: FakeFirebaseClient(), cursorStore: InMemoryCursorStore()),
                                        checkpointLog: FirebaseCheckpointService(client: FakeFirebaseClient()),
                                        tripService: FirebaseTripService(client: FakeFirebaseClient()),
                                        alertWriter: DerivedAlertWriter(publisher: FirebaseEventService(client: FakeFirebaseClient(), cursorStore: InMemoryCursorStore())),
                                        errorLogger: RecordingLogger())
        use(.ar)
        XCTAssertEqual(viewModel.steps(ofChild: "student_01").map(\.title), ["🚌 ركب", "🚌 نزل", "🏫 دخل المدرسة"])   // أول استخدام بالعربي
        use(.en)                                                                                                     // التبديل
        XCTAssertEqual(viewModel.steps(ofChild: "student_01").map(\.title), ["🚌 Boarded", "🚌 Got off", "🏫 At school"],
                       "المراحل تنحسب بلغة التطبيق الحالية، مو اللغة اللي انحفظت أول مرة")
    }

    // سهم "من ← إلى" في السجل يتبع اتجاه اللغة
    func testHistoryArrowFollowsDirection() {
        let from = "7:00", to = "7:20"
        use(.ar)
        XCTAssertEqual(L10n.tr("\(from) ← \(to)"), "7:00 ← 7:20")
        use(.en)
        XCTAssertEqual(L10n.tr("\(from) ← \(to)"), "7:00 → 7:20")
    }

    // حالة الدخول والتبويب في RootViewModel (يملكه التطبيق) — تغيير اللغة يعيد بناء الشاشات بس
    func testRootKeepsTabAndLoginAcrossRebuild() {
        let root = RootViewModel()
        root.logIn(as: .parent)
        root.selectedTab = 3                                                          // المستخدم في الإعدادات
        use(.en)                                                                      // تبديل اللغة ما يلمس RootViewModel
        XCTAssertEqual(root.loggedInRole, .parent, "ما يطلع من الحساب")
        XCTAssertEqual(root.selectedTab, 3, "يبقى على نفس التبويب")
        root.logOut()
        root.logInAsDriver(driverId: "driver_1")
        XCTAssertEqual(root.selectedTab, 0, "دخول جديد يبدأ من التبويب الأول")
    }

    // MARK: - بلاغ الغياب عند السائق: غائب / غائبة

    func testDriverAbsenceMessageIsGendered() {
        func alert(_ name: String, female: Bool, daysFromToday: Int) -> DriverAlert {
            DriverAlert(id: "a", kind: .absence, studentName: name, occurredAt: .now,
                        absenceDate: DayFormatter.string(daysFromToday: daysFromToday), isFemale: female)
        }
        use(.ar)
        XCTAssertEqual(alert("سلمان", female: false, daysFromToday: 0).message, "سلمان غائب اليوم")
        XCTAssertEqual(alert("دانة", female: true, daysFromToday: 0).message, "دانة غائبة اليوم", "البنت: غائبة")
        XCTAssertEqual(alert("دانة", female: true, daysFromToday: 1).message, "دانة غائبة غداً")
        use(.en)
        XCTAssertEqual(alert("Dana", female: true, daysFromToday: 0).message, "Dana is absent today")
        XCTAssertEqual(alert("Salman", female: false, daysFromToday: 1).message, "Salman is absent tomorrow")
    }
}

