import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// السائق يشوف ويستقبل تنبيهات حافلته الحالية فقط — نختبر DriverSessionViewModel الحقيقي فوق Firebase وهمي
@MainActor
final class DriverEventFilteringTests: XCTestCase {
    private var client: FakeFirebaseClient!            // Firebase وهمي
    private var notifier: RecordingNotifier!           // التنبيهات اللي طلعت
    private var logger: RecordingLogger!               // الأخطاء

    override func setUp() async throws {
        client = FakeFirebaseClient()
        notifier = RecordingNotifier()
        logger = RecordingLogger()
        client.responses["/data/students.json"] = Fixture.studentsJSON
        client.responses["/data/drivers/driver_1.json"] = #"{"code": "1001", "name": "سالم"}"#
        client.responses["/data/drivers/driver_4.json"] = #"{"code": 1004, "name": "خالد", "isSubstitute": true}"#
    }

    // جلسة سائق بالخدمات الحقيقية فوق الـ client الوهمي
    private func makeSession(driverId: String) -> DriverSessionViewModel {
        DriverSessionViewModel(driverId: driverId,
                               driverDirectory: FirebaseDriverService(client: client),
                               assignmentResolver: BusAssignmentResolver(),
                               studentDirectory: FirebaseStudentService(client: client),
                               parentDirectory: FirebaseParentService(client: client),
                               placesDirectory: FirebasePlacesService(client: client),
                               absenceRegistry: FirebaseAbsenceService(client: client, cursorStore: InMemoryCursorStore()),
                               eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                               notifier: notifier,
                               checkpointLog: FirebaseCheckpointService(client: client),
                               busStates: FirebaseBusStateService(client: client),
                               eventPublisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                               alertWriter: DerivedAlertWriter(publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore())),
                               tripEnder: TripEndService(studentDirectory: FirebaseStudentService(client: client),
                                                         checkpointLog: FirebaseCheckpointService(client: client),
                                                         busStates: FirebaseBusStateService(client: client),
                                                         publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                                         inspector: TripEndInspector()),
                               errorLogger: logger)
    }

    private func setBuses(bus1Substitute: (String, String, String) = ("", "", "")) {
        client.responses["/data/buses.json"] = Fixture.collection([
            "bus_1": Fixture.busJSON(primary: "driver_1", substitute: bus1Substitute),
            "bus_2": Fixture.busJSON(primary: "driver_2")
        ])
    }

    // MARK: - الأحداث

    func testDriverIsNotifiedOnlyForUrgentEventsOnOwnBus() async {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()                         // أول دورة: تحميل + أول قراءة (المؤشر يبدأ)

        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: now),        // حافلتي + عاجل ✓
            "e2": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_03", busId: "bus_2", timestamp: now + 1),    // حافلة ثانية ✗
            "e3": Fixture.eventJSON(type: "busApproaching", studentId: "student_02", busId: "bus_1", timestamp: now + 2)            // مو عاجل ✗
        ])
        await session.refresh()                         // دورة ثانية: الأحداث الجديدة

        XCTAssertEqual(notifier.sent.map(\.id), ["e1"], "يوصل تنبيه حافلتي العاجل فقط")
        XCTAssertTrue(notifier.sent.first?.isUrgent ?? false, "طفل داخل الحافلة = .timeSensitive")
        XCTAssertTrue(notifier.sent.first?.body.contains("سلمان العبدالله") ?? false, "التنبيه باسم الطفل")
        XCTAssertEqual(session.busEvents.map(\.id), ["e1"])
        XCTAssertEqual(session.activeUrgentAlert?.id, "e1", "الشاشة الحمراء تطلع")
    }

    // الشاشة الحمراء لازم تتصرف حسب جنس الطالب: "ما زال" للولد
    func testChildLeftOnBusAlertUsesMasculineForBoy() async {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds)   // سلمان (ولد)
        ])
        await session.refresh()
        XCTAssertEqual(session.activeUrgentAlert?.message, "⚠️ تنبيه عاجل: سلمان العبدالله ما زال داخل الحافلة بعد انتهاء الرحلة")
    }

    // ونفس الشاشة لازم تقول "ما زالت" للبنت
    func testChildLeftOnBusAlertUsesFeminineForGirl() async {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_02", busId: "bus_1", timestamp: Fixture.nowMilliseconds)   // دانة (بنت)
        ])
        await session.refresh()
        XCTAssertEqual(session.activeUrgentAlert?.message, "⚠️ تنبيه عاجل: دانة العبدالله ما زالت داخل الحافلة بعد انتهاء الرحلة")
    }

    func testDriverRosterContainsOnlyOwnBusStudents() async {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        XCTAssertEqual(Set(session.roster.keys), ["student_01", "student_02", "student_07"], "طلاب bus_1 فقط")
        XCTAssertEqual(session.students.first { $0.id == "student_01" }?.grade, "٢", "الصف الرقمي ينقرى ويظهر بالعربي")
    }

    // MARK: - نقاط التفتيش

    func testUnexpectedReadOnOwnBusNotifiesDriverWithCheckpointName() async {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        client.responses["/events.json"] = Fixture.collection([
            "a1": #"{"type": "anomaly", "studentId": "student_02", "busId": "bus_1", "checkpoint": "schoolGate", "timestamp": \#(Fixture.nowMilliseconds)}"#,
            "a2": #"{"type": "anomaly", "studentId": "student_03", "busId": "bus_2", "checkpoint": "busDoor", "timestamp": \#(Fixture.nowMilliseconds)}"#
        ])
        await session.refresh()
        XCTAssertEqual(notifier.sent.map(\.body), ["قراءة غير متوقعة لـ دانة العبدالله عند بوابة المدرسة"], "حافلتي فقط")
        XCTAssertFalse(notifier.sent.first?.isUrgent ?? true)
        XCTAssertNil(session.activeUrgentAlert, "القراءة غير المتوقعة ما تفتح الشاشة الحمراء")
    }

    func testStudentLocationComesFromCheckpoints() async {
        setBuses()
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: Fixture.nowMilliseconds)
        ])
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        XCTAssertEqual(session.students.first { $0.id == "student_01" }?.locationTitle, "في الباص · ذهاب")
        XCTAssertEqual(session.students.first { $0.id == "student_07" }?.locationTitle, "لم تركب بعد")
    }

    // MARK: - "تحققت من الحافلة"

    private func sessionWithForgottenChild(seatWeight: Double) async -> DriverSessionViewModel {
        setBuses()
        client.responses["/busState/bus_1.json"] = #"{"seatWeightKg": \#(seatWeight)}"#
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds)
        ])
        await session.refresh()
        return session
    }

    func testVerifyKeepsAlertWhileSeatsStillHaveWeight() async throws {
        let session = await sessionWithForgottenChild(seatWeight: 22)
        session.verifyBusChecked()
        try await waitUntil { !session.isVerifying && session.verificationMessage != nil }
        XCTAssertNotNil(session.activeUrgentAlert, "الحساس للحين يقيس وزن = التنبيه ما ينقفل")
        XCTAssertTrue(session.verificationMessage?.contains("22") ?? false)
        XCTAssertFalse(client.sentRequests.contains { $0.path == "/events/e1.json" }, "ما انحل")
    }

    func testVerifyResolvesWhenSeatsAreEmpty() async throws {
        let session = await sessionWithForgottenChild(seatWeight: 0)
        session.verifyBusChecked()
        try await waitUntil { session.activeUrgentAlert == nil }
        let resolve = client.sentRequests.first { $0.path == "/events/e1.json" && $0.method == .patch }
        XCTAssertNotNil(resolve?.body["resolvedAt"], "resolvedAt = ما فيه تصعيد")
        XCTAssertEqual(session.urgentAlertsCount, 0)
    }

    // MARK: - "إنهاء الرحلة" من تطبيق السائق

    func testEndTripWithStudentOnBusWritesChildLeftOnBusForThatStudent() async throws {
        setBuses()
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: Fixture.nowMilliseconds)   // دانة للحين راكبة
        ])
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        session.endTrip()
        try await waitUntil { !session.isEndingTrip && client.sentRequests.contains { $0.path == "/events.json" } }
        let event = client.sentRequests.first { $0.path == "/events.json" }
        XCTAssertEqual(event?.body["type"] as? String, "childLeftOnBus")
        XCTAssertEqual(event?.body["studentId"] as? String, "student_02")
        XCTAssertNil(session.endTripMessage, "فيه منسي → الشاشة الحمراء بدل الرسالة")
    }

    func testEndTripWithWeightOnlyReportsUnknownStudent() async throws {
        setBuses()
        client.responses["/busState/bus_1.json"] = #"{"seatWeightKg": 18}"#
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        session.endTrip()
        try await waitUntil { !session.isEndingTrip && client.sentRequests.contains { $0.path == "/events.json" } }
        XCTAssertEqual(client.sentRequests.first { $0.path == "/events.json" }?.body["studentId"] as? String, "unknown")
    }

    func testEndTripOnEmptyBusWritesNothing() async throws {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        session.endTrip()
        try await waitUntil { session.endTripMessage != nil }
        XCTAssertEqual(session.endTripMessage, "الحافلة فاضية — ما فيه أحد منسي")
        XCTAssertFalse(client.sentRequests.contains { $0.path == "/events.json" })
    }

    // ينتظر لين يتحقق الشرط (التحقق يشتغل في Task)
    private func waitUntil(timeout: TimeInterval = 2, _ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            guard Date() < deadline else { return XCTFail("انتهى الوقت") }
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    // MARK: - السائق البديل

    func testReplacedPrimaryDriverSeesNoStudentsOrAlerts() async {
        setBuses(bus1Substitute: ("driver_4", Fixture.day(0), Fixture.day(6)))
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds)
        ])
        await session.refresh()

        XCTAssertTrue(session.roster.isEmpty, "السائق المستبدل ما يشوف الطلاب")
        XCTAssertTrue(notifier.sent.isEmpty, "وما يوصله أي تنبيه")
        XCTAssertTrue(session.unassignedMessage?.hasPrefix("تم تكليف سائق بديل لحافلتك حتى") ?? false)
    }

    func testSubstituteSeesAssignedBusAndBadge() async {
        setBuses(bus1Substitute: ("driver_4", Fixture.day(0), Fixture.day(6)))
        let session = makeSession(driverId: "driver_4")
        await session.refresh()
        XCTAssertEqual(session.busId, "bus_1")
        XCTAssertEqual(Set(session.roster.keys), ["student_01", "student_02", "student_07"])
        XCTAssertTrue(session.substituteBadgeText?.hasPrefix("سائق بديل حتى") ?? false)
    }

    func testSubstituteDoesNotSeeAbsencesFromBeforeAssignment() async {
        setBuses(bus1Substitute: ("driver_4", Fixture.day(0), Fixture.day(6)))
        let session = makeSession(driverId: "driver_4")
        await session.refresh()
        client.responses["/absences.json"] = Fixture.collection([
            "a_old": Fixture.absenceJSON(studentId: "student_01", busId: "bus_1", date: Fixture.day(-1), createdAt: Fixture.yesterdayMilliseconds),   // قبل التكليف ✗
            "a_new": Fixture.absenceJSON(studentId: "student_02", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds),          // ✓
            "a_bus2": Fixture.absenceJSON(studentId: "student_03", busId: "bus_2", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds)          // حافلة ثانية ✗
        ])
        await session.refresh()

        XCTAssertEqual(session.alerts.map(\.id), ["a_new"])
        XCTAssertEqual(notifier.sent.map(\.id), ["a_new"])
    }

    func testUnassignedSubstituteSeesNothing() async {
        setBuses()
        let session = makeSession(driverId: "driver_4")
        await session.refresh()
        XCTAssertNil(session.busId)
        XCTAssertEqual(session.unassignedMessage, "لا توجد حافلة مسندة لك اليوم")
        XCTAssertTrue(session.roster.isEmpty)
    }

    // MARK: - الغياب

    func testAbsenceTodayMarksStudentAbsentAndNotifiesDriver() async {
        setBuses()
        let session = makeSession(driverId: "driver_1")
        await session.refresh()
        client.responses["/absences.json"] = Fixture.collection([
            "a1": Fixture.absenceJSON(studentId: "student_02", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds)
        ])
        await session.refresh()

        XCTAssertEqual(session.students.first { $0.id == "student_02" }?.isAbsentToday, true)
        XCTAssertEqual(session.absentTodayCount, 1)
        XCTAssertEqual(session.presentTodayCount, 2)
        XCTAssertEqual(notifier.sent.first?.body, "دانة العبدالله غائبة اليوم", "دانة بنت: غائبة (مثل ركبت)")
        XCTAssertFalse(notifier.sent.first?.isUrgent ?? true, "الغياب مو عاجل")
    }
}
