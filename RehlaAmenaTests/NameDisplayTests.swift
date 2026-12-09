import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// الأسماء واللوحات حسب اللغة (nameEn / plateEn)، وحرف الأفاتار، والتحية حسب الوقت
// كل اختبار يرجّع اللغة زي ما كانت عشان باقي الاختبارات تشتغل على العربي
@MainActor
final class NameDisplayTests: XCTestCase {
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

    // MARK: - الدالة الوحيدة

    func testDisplayUsesEnglishOnlyWhenLanguageIsEnAndFieldIsFilled() {
        use(.en)
        XCTAssertEqual(L10n.display(arabic: "سلمان العبدالله", english: "Salman Al-Abdullah"), "Salman Al-Abdullah")
        XCTAssertEqual(L10n.display(arabic: "سلمان العبدالله", english: nil), "سلمان العبدالله", "بدون nameEn = العربي")
        XCTAssertEqual(L10n.display(arabic: "سلمان العبدالله", english: "  "), "سلمان العبدالله", "حقل فاضي = العربي")
        use(.ar)
        XCTAssertEqual(L10n.display(arabic: "سلمان العبدالله", english: "Salman Al-Abdullah"), "سلمان العبدالله", "العربي دائمًا بالعربي")
    }

    func testModelsUseTheSameDisplayFunction() {
        let student = StudentProfile(name: "دانة العبدالله", parentId: "parent_01", busId: "bus_1", stopId: "stop_01",
                                     grade: "2", nameEn: "Dana Al-Abdullah")
        let parent = ParentProfile(name: "ناصر العبدالله", phone: "0500000001", childIds: nil, nameEn: "Nasser Al-Abdullah")
        let driver = DriverProfile(code: "1001", name: "سالم العتيبي", phone: nil, isSubstitute: false, nameEn: "Salem Al-Otaibi")
        let unnamed = DriverProfile(code: "1004", name: nil, phone: nil, isSubstitute: true, nameEn: "Ghost")
        let bus = BusProfile(number: nil, plate: "أ ب ح 1001", schoolId: nil, schoolName: nil, primaryDriverId: nil,
                             studentCount: nil, substitute: nil, plateEn: "A B J 1001")
        use(.en)
        XCTAssertEqual([student.displayName, parent.displayName, driver.displayName, bus.displayPlate],
                       ["Dana Al-Abdullah", "Nasser Al-Abdullah", "Salem Al-Otaibi", "A B J 1001"])
        XCTAssertNil(unnamed.displayName, "سائق بدون اسم يبقى بدون اسم (الشاشة تعرض البديل)")
        use(.ar)
        XCTAssertEqual([student.displayName, parent.displayName, driver.displayName, bus.displayPlate],
                       ["دانة العبدالله", "ناصر العبدالله", "سالم العتيبي", "أ ب ح 1001"])
    }

    // nameEn ينقرى من Firebase (الحقل اختياري: بدونه تنقرى البيانات القديمة عادي)
    func testFirebaseRecordsDecodeOptionalEnglishFields() async throws {
        use(.en)
        let client = FakeFirebaseClient()
        client.responses["/data/students/student_02.json"] = #"{"name": "دانة العبدالله", "nameEn": "Dana Al-Abdullah", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_01"}"#
        client.responses["/data/students/student_07.json"] = #"{"name": "لمى الزهراني", "parentId": "parent_04", "busId": "bus_1", "stopId": "stop_10"}"#
        let service = FirebaseStudentService(client: client)
        let withEnglish = try await service.student(withId: "student_02")
        let withoutEnglish = try await service.student(withId: "student_07")
        XCTAssertEqual(withEnglish?.displayName, "Dana Al-Abdullah")
        XCTAssertEqual(withoutEnglish?.displayName, "لمى الزهراني", "بيانات بدون nameEn تشتغل وتعرض العربي")
    }

    // MARK: - الإشعار: الجملة والاسم كلهم إنجليزي

    func testBoardedNotificationUsesEnglishName() async {
        use(.en)
        let client = FakeFirebaseClient()
        let notifier = RecordingNotifier()
        client.responses["/data/students/student_02.json"] = #"{"name": "دانة العبدالله", "nameEn": "Dana Al-Abdullah", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_01", "gender": "أنثى"}"#
        let viewModel = NotificationsViewModel(eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                               studentDirectory: FirebaseStudentService(client: client),
                                               notifier: notifier, errorLogger: RecordingLogger(), parentId: "parent_01",
                                               checkpointLog: FirebaseCheckpointService(client: client),
                                               passCursor: InMemoryCursorStore())
        await viewModel.processNewPasses()                                            // أول دورة: المؤشر يبدأ
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: Fixture.nowMilliseconds)
        ])
        await viewModel.processNewPasses()
        XCTAssertEqual(notifier.sent.map(\.body), ["Dana Al-Abdullah boarded the bus"])
    }

    // MARK: - حرف الأفاتار من الاسم المعروض

    func testAvatarInitialFollowsDisplayedName() async {
        let client = FakeFirebaseClient()
        client.responses["/data/parents/parent_01.json"] = #"{"name": "ناصر العبدالله", "nameEn": "Nasser Al-Abdullah", "phone": "0500000001", "childIds": ["student_01"]}"#
        client.responses["/data/students.json"] = #"{"student_01": {"name": "سلمان العبدالله", "nameEn": "Salman Al-Abdullah", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_10", "grade": 2, "gender": "ذكر"}}"#
        client.responses["/data/buses.json"] = #"{"bus_1": {"plate": "أ ب ح 1001", "plateEn": "A B J 1001"}}"#
        let viewModel = FamilyViewModel(parentId: "parent_01",
                                        family: FamilyService(parents: FirebaseParentService(client: client), students: FirebaseStudentService(client: client)),
                                        parentDirectory: FirebaseParentService(client: client),
                                        placesDirectory: FirebasePlacesService(client: client),
                                        driverDirectory: FirebaseDriverService(client: client),
                                        assignmentResolver: BusAssignmentResolver(),
                                        eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                        absenceRegistry: FirebaseAbsenceService(client: client, cursorStore: InMemoryCursorStore()),
                                        checkpointLog: FirebaseCheckpointService(client: client),
                                        tripService: FirebaseTripService(client: client),
                                        alertWriter: DerivedAlertWriter(publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore())),
                                        errorLogger: RecordingLogger())
        await viewModel.loadReferenceData()
        await viewModel.refresh()
        use(.ar)
        XCTAssertEqual(viewModel.childCards.first?.initial, "س")
        XCTAssertEqual(viewModel.childCards.first?.bus, "أ ب ح 1001")
        XCTAssertEqual(viewModel.parentName, "ناصر العبدالله")
        use(.en)                                                                      // نفس البيانات، اللغة تغيّرت
        XCTAssertEqual(viewModel.childCards.first?.name, "Salman Al-Abdullah")
        XCTAssertEqual(viewModel.childCards.first?.initial, "S", "حرف الأفاتار من الاسم المعروض")
        XCTAssertEqual(viewModel.childCards.first?.bus, "A B J 1001")
        XCTAssertEqual(viewModel.parentName, "Nasser Al-Abdullah")
        XCTAssertEqual(viewModel.parentNameForMessages, "ناصر العبدالله", "رسائل القائد تنحفظ بالاسم العربي كما في Firebase")
    }

    // MARK: - التحية حسب الوقت

    private func date(hour: Int, minute: Int = 0, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: hour, minute: minute))!
    }

    func testGreetingFollowsTimeOfDayInBothLanguages() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Riyadh")!                     // توقيت ثابت للاختبار
        use(.ar)
        XCTAssertEqual(TimeGreeting.text(for: "ناصر", at: date(hour: 7, calendar: calendar), calendar: calendar), "صباح الخير، ناصر")
        XCTAssertEqual(TimeGreeting.text(for: "ناصر", at: date(hour: 11, minute: 59, calendar: calendar), calendar: calendar), "صباح الخير، ناصر", "قبل ١٢ = صباح")
        XCTAssertEqual(TimeGreeting.text(for: "ناصر", at: date(hour: 12, calendar: calendar), calendar: calendar), "مساء الخير، ناصر", "١٢ الظهر = مساء")
        use(.en)
        XCTAssertEqual(TimeGreeting.text(for: "Nasser", at: date(hour: 9, calendar: calendar), calendar: calendar), "Good morning, Nasser")
        XCTAssertEqual(TimeGreeting.text(for: "Nasser", at: date(hour: 18, calendar: calendar), calendar: calendar), "Good evening, Nasser")
    }

    // MARK: - المدارس ونقاط الركوب

    func testSchoolAndStopNamesFollowLanguage() async throws {
        let client = FakeFirebaseClient()
        client.responses["/data/stops.json"] = #"{"_info": {"note": "ملاحظة"}, "stop_10": {"name": "حي الندى", "nameEn": "Al-Nada District", "lat": 39.99, "lng": 116.32}, "stop_03": {"name": "حي الملقا"}}"#
        client.responses["/data/schools/school_1.json"] = #"{"name": "الابتدائية التجريبية الأولى", "nameEn": "First Model Primary School"}"#
        let places = FirebasePlacesService(client: client)
        use(.ar)
        let arabicStops = try await places.stopNames()
        XCTAssertEqual(arabicStops["stop_10"], "حي الندى")
        let arabicSchool = try await places.schoolName(withId: "school_1")
        XCTAssertEqual(arabicSchool, "الابتدائية التجريبية الأولى")
        use(.en)
        let englishStops = try await places.stopNames()
        XCTAssertEqual(englishStops["stop_10"], "Al-Nada District")
        XCTAssertEqual(englishStops["stop_03"], "حي الملقا", "بدون nameEn = العربي")
        let englishSchool = try await places.schoolName(withId: "school_1")
        XCTAssertEqual(englishSchool, "First Model Primary School")
    }

    // نقل محطة دانة على مسار الرياض يحافظ على اسمها الإنجليزي
    func testRiyadhStopOverrideKeepsEnglishName() {
        use(.en)
        let stops = ["stop_01": Stop(name: "حي الياسمين", lat: 40.0, lng: 116.39, nameEn: "Al-Yasmin District")]
        XCTAssertEqual(ReplayRoute.riyadhCar.applyingStopOverrides(to: stops)["stop_01"]?.displayName, "Al-Yasmin District")
    }
}

