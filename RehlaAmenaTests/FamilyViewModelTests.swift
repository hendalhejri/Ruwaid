import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// شاشات ولي الأمر تعرض أطفاله الحقيقيين من /data — نختبر FamilyViewModel الحقيقي فوق Firebase وهمي
@MainActor
final class FamilyViewModelTests: XCTestCase {
    private var client: FakeFirebaseClient!
    private var viewModel: FamilyViewModel!

    override func setUp() async throws {
        client = FakeFirebaseClient()
        client.responses["/data/parents/parent_01.json"] = #"{"name": "ناصر العبدالله", "phone": "0500000001", "childIds": ["student_01", "student_02"]}"#
        client.responses["/data/students.json"] = Fixture.studentsJSON
        client.responses["/data/buses.json"] = Fixture.collection(["bus_1": Fixture.busJSON(primary: "driver_1")])
        client.responses["/data/drivers/driver_1.json"] = #"{"code": "1001", "name": "سالم العتيبي", "phone": "0500000901"}"#
        client.responses["/data/schools/school_1.json"] = #"{"name": "الابتدائية الأولى"}"#
        client.responses["/data/stops.json"] = #"{"stop_10": {"name": "حي الندى"}, "stop_01": {"name": "حي الياسمين"}}"#
        viewModel = FamilyViewModel(parentId: "parent_01",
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
    }

    func testShowsOnlyThisParentsChildrenWithRealData() {
        XCTAssertEqual(viewModel.childCards.map(\.name), ["سلمان العبدالله", "دانة العبدالله"], "أطفال parent_01 بترتيب childIds — مو لمى")
        let salman = viewModel.childCards[0]
        XCTAssertEqual(salman.shortGrade, "الصف الثاني", "الصف الرقمي 2 → الثاني")
        XCTAssertEqual(salman.school, "الابتدائية الأولى")
        XCTAssertEqual(salman.bus, "plate-driver_1", "لوحة الحافلة")
        XCTAssertEqual(salman.pickup, "حي الندى")
        XCTAssertEqual(salman.card, "مفعّلة · TAG-0001")
        XCTAssertEqual(viewModel.parentName, "ناصر العبدالله")
        XCTAssertEqual(viewModel.leaderName, "سالم العتيبي", "قائد المركبة = سائق حافلة الطفل الحقيقي")
    }

    func testStatusAndTimelineComeFromCheckpointPasses() async {
        XCTAssertEqual(viewModel.status(ofChild: "student_02").title, "لم تركب بعد", "بدون مرور اليوم = في البيت")
        let now = Fixture.nowMilliseconds
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: now),
            "p2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: now + 60_000),
            "p3": Fixture.passJSON(student: "student_07", "busDoor", "in", timestamp: now)          // طفل غيري ما يدخل
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.status(ofChild: "student_01").title, "نزل من الباص", "نزل ولم يدخل المدرسة بعد")
        let steps = viewModel.steps(ofChild: "student_01")
        XCTAssertEqual(steps.map(\.title), ["🚌 ركب", "🚌 نزل", "🏫 دخل المدرسة"])
        XCTAssertEqual(steps.map(\.isDone), [true, true, false])
        XCTAssertEqual(viewModel.todayEvents.map(\.title), ["نزل سلمان من الباص", "ركب سلمان الباص"], "الأحدث أول، وأطفالي فقط")
    }

    func testReturnTripSwitchesTimelineAndTitle() async {
        let start = Fixture.nowMilliseconds - 600_000
        func at(_ minute: Double) -> Double { start + minute * 60_000 }
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: at(0)),
            "p2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: at(1)),
            "p3": Fixture.passJSON(student: "student_01", "schoolGate", "in", timestamp: at(2)),
            "p4": Fixture.passJSON(student: "student_01", "schoolGate", "out", timestamp: at(3))   // طلع من المدرسة → العودة
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.legTitle(ofChild: "student_01"), "رحلة العودة")
        XCTAssertEqual(viewModel.steps(ofChild: "student_01").map(\.title), ["🏫 طلع من المدرسة", "🚌 ركب", "🏠 وصل البيت"])
        XCTAssertEqual(viewModel.steps(ofChild: "student_01").map(\.isDone), [true, false, false])
        XCTAssertEqual(viewModel.status(ofChild: "student_01").title, "طلع من المدرسة · بانتظار الباص")

        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: at(0)),
            "p2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: at(1)),
            "p3": Fixture.passJSON(student: "student_01", "schoolGate", "in", timestamp: at(2)),
            "p4": Fixture.passJSON(student: "student_01", "schoolGate", "out", timestamp: at(3)),
            "p5": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: at(4)),     // ركب للعودة
            "p6": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: at(5))     // وصل البيت
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.steps(ofChild: "student_01").map(\.isDone), [true, true, true])
        XCTAssertEqual(viewModel.status(ofChild: "student_01").title, "وصل البيت")
        XCTAssertEqual(Array(viewModel.todayEvents.prefix(3).map(\.title)), ["وصل سلمان البيت", "ركب سلمان باص العودة", "طلع سلمان من المدرسة"])
        XCTAssertEqual(viewModel.legTitle(ofChild: "student_02"), "رحلة الذهاب", "دانة ما طلعت من المدرسة")
    }

    func testAbsenceShowsGenderedStatus() async {
        client.responses["/absences.json"] = Fixture.collection([
            "a1": Fixture.absenceJSON(studentId: "student_02", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds)
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.status(ofChild: "student_02").title, "غائبة اليوم")
    }

    func testAttentionAlertsShowEscalationAndMissedEntryForOwnChildrenOnly() async {
        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_02", busId: "bus_1", timestamp: now),               // للسائق
            "e1_escalated": Fixture.eventJSON(type: "childLeftOnBusEscalated", studentId: "student_02", busId: "bus_1", timestamp: now + 1),
            "m1": Fixture.eventJSON(type: "missedSchoolEntry", studentId: "student_07", busId: "bus_1", timestamp: now + 2)       // طفل غيري
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.attentionAlerts.map(\.title), ["🚨 تصعيد: دانة ما زالت داخل الحافلة ولم يتحقق السائق"])
        XCTAssertTrue(viewModel.hasAttentionAlerts, "نقطة الجرس الحمراء")
    }

    func testParentAppWritesMissedSchoolEntryWhenTimeoutPassed() async {
        let longAgo = Fixture.nowMilliseconds - (Config.Checkpoints.missedEntryTimeout + 5) * 1000
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: longAgo - 1000),
            "p2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: longAgo)
        ])
        await viewModel.refresh()
        let written = client.sentRequests.first { $0.path == "/events/missedSchoolEntry_p2.json" }
        XCTAssertEqual(written?.body["type"] as? String, "missedSchoolEntry", "ما فيه خادم: التطبيق يكتب التنبيه لما يحين وقته")
    }

    func testAbsenceIsReportedForTheSelectedChild() async throws {
        await viewModel.reportAbsence(childId: "student_02", tripName: "الذهاب فقط", reason: "", date: Fixture.day(0))
        let absence = try XCTUnwrap(client.sentRequests.first { $0.path == "/absences.json" })
        XCTAssertEqual(absence.body["studentId"] as? String, "student_02", "البلاغ للطفل المختار مو الأول")
        XCTAssertEqual(absence.body["busId"] as? String, "bus_1")
        XCTAssertNil(absence.body["reason"], "السبب الفاضي ما ينكتب")
        XCTAssertFalse(client.sentRequests.contains { $0.path == "/trip.json" }, "/trip القديم ما عاد يُستخدم — المدرسة تقرأ /absences")
    }

    func testAbsenceFormChoosesFirstChildByDefaultAndHonorsSelection() {
        let children = viewModel.childCards
        let form = AbsenceReportViewModel()
        XCTAssertEqual(form.selectedChild(from: children)?.id, "student_01", "بدون اختيار = الطفل الأول")
        form.selectChild(children[1])
        XCTAssertEqual(form.selectedChild(from: children)?.id, "student_02")
        XCTAssertEqual(AbsenceReportViewModel(preselectedChildId: "student_02").selectedChild(from: children)?.id, "student_02",
                       "من ملف الطفل: البلاغ لنفس الطفل")
    }

    func testLateEntryRemovesAttentionAlertAndMarksItResolved() async {
        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "missedSchoolEntry_p2": Fixture.eventJSON(type: "missedSchoolEntry", studentId: "student_01", busId: "bus_1", timestamp: now,
                                                      causeEventId: "p2"),
            "missedSchoolEntry_p2_resolved": Fixture.eventJSON(type: "lateSchoolEntry", studentId: "student_01", busId: "bus_1", timestamp: now + 1,
                                                               causeEventId: "missedSchoolEntry_p2", lateMinutes: 3)
        ])
        await viewModel.refresh()
        XCTAssertTrue(viewModel.attentionAlerts.isEmpty, "وصل بعد التنبيه = يختفي من يحتاج انتباهك")
        XCTAssertEqual(viewModel.todayEvents.first?.title, "✅ وصل سلمان المدرسة (متأخر ٣ دقائق)")
        XCTAssertEqual(viewModel.todayEvents.first { $0.title.contains("ولم يدخل") }?.detail, "✅ تم الحل")
    }
}
