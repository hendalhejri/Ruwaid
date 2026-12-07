import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// لوحة المدرسة: كل الطلاب ومكانهم، وتنبيهات المدرسة فقط، واللي نزلوا وما دخلوا، وكتابة التصعيد
@MainActor
final class SchoolDashboardViewModelTests: XCTestCase {
    private var client: FakeFirebaseClient!
    private var dashboard: SchoolDashboardViewModel!

    override func setUp() async throws {
        client = FakeFirebaseClient()
        client.responses["/data/students.json"] = Fixture.studentsJSON
        client.responses["/data/drivers.json"] = Fixture.driversJSON
        client.responses["/data/buses.json"] = Fixture.collection([
            "bus_1": Fixture.busJSON(primary: "driver_1"),
            "bus_2": Fixture.busJSON(primary: "driver_2")
        ])
        // بيانات أولياء أمور الطلاب في Fixture.studentsJSON (parent_01 لسلمان ودانة، parent_02 لمها)
        client.responses["/data/parents/parent_01.json"] = #"{"name": "ناصر العبدالله", "phone": "0500000001", "childIds": ["student_01", "student_02"]}"#
        client.responses["/data/parents/parent_02.json"] = #"{"name": "خالد الدوسري", "phone": "0500000002", "childIds": ["student_03"]}"#
        dashboard = SchoolDashboardViewModel(studentDirectory: FirebaseStudentService(client: client),
                                             driverDirectory: FirebaseDriverService(client: client),
                                             checkpointLog: FirebaseCheckpointService(client: client),
                                             eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                             absenceRegistry: FirebaseAbsenceService(client: client, cursorStore: InMemoryCursorStore()),
                                             alertWriter: DerivedAlertWriter(publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                                                             policy: CheckpointAlertPolicy(escalationTimeout: 60, missedEntryTimeout: 600, missedBoardingTimeout: 600)),
                                             assignmentResolver: BusAssignmentResolver(),
                                             parentDirectory: FirebaseParentService(client: client),   // بيانات أولياء الأمور للمدرسة
                                             errorLogger: RecordingLogger())
    }

    func testAllStudentsWithCurrentLocationAndOffBusList() async {
        let now = Fixture.nowMilliseconds
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: now - 2000),
            "p2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: now - 1000),   // نزل وما دخل
            "p3": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: now)            // في الباص
        ])
        await dashboard.refresh()
        let rows = Dictionary(uniqueKeysWithValues: dashboard.studentRows.map { ($0.id, $0.statusTitle) })
        XCTAssertEqual(rows["student_01"], "نزل من الباص")
        XCTAssertEqual(rows["student_02"], "في الباص · ذهاب")
        XCTAssertEqual(rows["student_03"], "لم تركب بعد", "كل الحافلات")
        XCTAssertEqual(dashboard.offBusStudents.map(\.id), ["student_01"])
        XCTAssertEqual(dashboard.studentsOnBoardCount, 1)
        XCTAssertEqual(dashboard.busCards.first { $0.busId == "bus_1" }?.onBoard, 1)
    }

    func testReturnTripStatesHaveClearArabicTitles() async {
        let start = Fixture.nowMilliseconds - 600_000
        func at(_ minute: Double) -> Double { start + minute * 60_000 }
        client.responses["/checkpoints.json"] = Fixture.collection([
            "a1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: at(0)),
            "a2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: at(1)),
            "a3": Fixture.passJSON(student: "student_01", "schoolGate", "in", timestamp: at(2)),
            "a4": Fixture.passJSON(student: "student_01", "schoolGate", "out", timestamp: at(3)),    // سلمان: طلع
            "b1": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: at(0)),
            "b2": Fixture.passJSON(student: "student_02", "busDoor", "out", timestamp: at(1)),
            "b3": Fixture.passJSON(student: "student_02", "schoolGate", "in", timestamp: at(2)),
            "b4": Fixture.passJSON(student: "student_02", "schoolGate", "out", timestamp: at(3)),
            "b5": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: at(4))         // دانة: ركبت للعودة
        ])
        await dashboard.refresh()
        let rows = Dictionary(uniqueKeysWithValues: dashboard.studentRows.map { ($0.id, $0.statusTitle) })
        XCTAssertEqual(rows["student_01"], "طلع من المدرسة · بانتظار الباص")
        XCTAssertEqual(rows["student_02"], "في الباص · عودة")
        XCTAssertEqual(dashboard.studentsOnBoardCount, 1, "الراكب للعودة ينحسب داخل الباص")
    }

    func testSchoolSeesOnlySchoolAlertsAndWritesDueEscalation() async {
        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: now - 120_000),   // للسائق، ومهلته خلصت
            "m1": Fixture.eventJSON(type: "missedSchoolEntry", studentId: "student_03", busId: "bus_2", timestamp: now),
            "x1": Fixture.eventJSON(type: "busApproaching", studentId: "student_02", busId: "bus_1", timestamp: now)             // لولي الأمر فقط
        ])
        await dashboard.refresh()
        XCTAssertEqual(dashboard.alerts.map(\.title), ["نزلت مها الدوسري من الباص ولم تدخل المدرسة"], "اللي يخص المدرسة بس")
        XCTAssertNotNil(client.sentRequests.first { $0.path == "/events/e1_escalated.json" }, "المدرسة تكتب التصعيد لما يحين وقته")
    }

    func testWeightOnlyEscalationShowsUnknownStudent() async {
        client.responses["/events.json"] = Fixture.collection([
            "e9_escalated": Fixture.eventJSON(type: "childLeftOnBusEscalated", studentId: "unknown", busId: "bus_1", timestamp: Fixture.nowMilliseconds)
        ])
        await dashboard.refresh()
        XCTAssertEqual(dashboard.alerts.first?.title, "🚨 تصعيد: طالب غير معروف (حساس الوزن) ما زال داخل الحافلة ولم يتحقق السائق")
    }

    func testSchoolSeesLateArrivalInsteadOfResolvedMissedAlert() async {
        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "m1": Fixture.eventJSON(type: "missedSchoolEntry", studentId: "student_03", busId: "bus_2", timestamp: now, resolvedAt: now + 1),
            "m1_resolved": Fixture.eventJSON(type: "lateSchoolEntry", studentId: "student_03", busId: "bus_2", timestamp: now + 1,
                                             causeEventId: "m1", lateMinutes: 4)
        ])
        await dashboard.refresh()
        XCTAssertEqual(dashboard.alerts.map(\.title), ["✅ وصلت مها الدوسري المدرسة (متأخرة ٤ دقائق)"], "القديم انحل واختفى")
        XCTAssertEqual(dashboard.alerts.first?.kind, .safe)
    }

    // المدرسة تحتاج اسم وجوال ولي الأمر لكل طالب (للتواصل عند الغياب أو الطارئ) — بدون اتصال هاتفي يدوي لتتبّع البيانات
    func testSchoolSeesParentContactInfoForStudents() async {
        await dashboard.refresh()
        let rows = Dictionary(uniqueKeysWithValues: dashboard.studentRows.map { ($0.id, $0) })
        XCTAssertEqual(rows["student_01"]?.parentName, "ناصر العبدالله", "سلمان وليه ناصر")
        XCTAssertEqual(rows["student_01"]?.parentPhone, "0500000001")
        XCTAssertEqual(rows["student_03"]?.parentName, "خالد الدوسري", "مها وليها خالد (ولي أمر مختلف)")
        XCTAssertEqual(rows["student_03"]?.parentPhone, "0500000002")
    }

    // عدد الغائبين اليوم لازم يطابق بلاغات /absences (خانة ملخص اليوم الرابعة عند المدرسة)
    func testAbsentTodayCountMatchesAbsenceReports() async {
        client.responses["/absences.json"] = Fixture.collection([
            "a1": Fixture.absenceJSON(studentId: "student_01", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds),
            "a2": Fixture.absenceJSON(studentId: "student_03", busId: "bus_2", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds),
            "a_old": Fixture.absenceJSON(studentId: "student_02", busId: "bus_1", date: Fixture.day(-1), createdAt: Fixture.yesterdayMilliseconds)   // يوم ثاني: لا يُحسب
        ])
        await dashboard.refresh()
        XCTAssertEqual(dashboard.absentTodayCount, 2)
    }
}
