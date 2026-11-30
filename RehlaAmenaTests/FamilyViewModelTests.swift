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
                                    tripService: FirebaseTripService(client: client),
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

    func testStatusUsesLiveStatusAndChildGender() async {
        XCTAssertEqual(viewModel.status(ofChild: "student_01").title, "في الباص", "status = onBus من ESP32")
        XCTAssertEqual(viewModel.status(ofChild: "student_02").title, "لم تركب بعد", "بنت: تركب")
        client.responses["/absences.json"] = Fixture.collection([
            "a1": Fixture.absenceJSON(studentId: "student_02", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds)
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.status(ofChild: "student_02").title, "غائبة اليوم")
    }

    func testTodayEventsAreGenderedAndOnlyForOwnChildren() async {
        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "boarded", studentId: "student_02", busId: "bus_1", timestamp: now),
            "e2": Fixture.eventJSON(type: "boarded", studentId: "student_07", busId: "bus_1", timestamp: now + 1),     // طفل غيري
            "e3": Fixture.eventJSON(type: "droppedAtSchool", studentId: "student_01", busId: "bus_1", timestamp: now + 2)
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.todayEvents.map(\.title), ["وصل سلمان المدرسة", "ركبت دانة الباص"], "الأحدث أول، وبتصريف الجنس")
        XCTAssertEqual(viewModel.status(ofChild: "student_01").title, "وصل المدرسة")
    }

    func testAttentionAlertsUseRealChildNamesInsteadOfTripChannel() async {
        let now = Fixture.nowMilliseconds
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_02", busId: "bus_1", timestamp: now),
            "e2": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_07", busId: "bus_1", timestamp: now + 1)   // طفل غيري
        ])
        await viewModel.refresh()
        XCTAssertEqual(viewModel.attentionAlerts.map(\.title), ["دانة ما زالت داخل الحافلة"], "اسم حقيقي وبتصريف البنت — مو «سارة»")
        XCTAssertTrue(viewModel.hasAttentionAlerts, "نقطة الجرس الحمراء")
        XCTAssertEqual(viewModel.homeAlert?.kind, .important)
    }

    func testAbsenceIsReportedForTheSelectedChild() async throws {
        await viewModel.reportAbsence(childId: "student_02", tripName: "الذهاب فقط", reason: "", date: Fixture.day(0))
        let absence = try XCTUnwrap(client.sentRequests.first { $0.path == "/absences.json" })
        XCTAssertEqual(absence.body["studentId"] as? String, "student_02", "البلاغ للطفل المختار مو الأول")
        XCTAssertEqual(absence.body["busId"] as? String, "bus_1")
        XCTAssertNil(absence.body["reason"], "السبب الفاضي ما ينكتب")
        XCTAssertTrue(client.sentRequests.contains { $0.path == "/trip.json" && $0.method == .patch }, "لوحة المدرسة تشوف الغياب")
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
}
