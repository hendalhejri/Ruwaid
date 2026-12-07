import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// سجل الرحلات: الأيام والملخص من بيانات FamilyViewModel الحقيقية، وفلترة الفترة (أسبوع/شهر) فعليًا
@MainActor
final class HistoryViewModelTests: XCTestCase {
    private var client: FakeFirebaseClient!
    private var family: FamilyViewModel!
    private var history: HistoryViewModel!

    override func setUp() async throws {
        client = FakeFirebaseClient()
        client.responses["/data/parents/parent_01.json"] = #"{"name": "ناصر العبدالله", "phone": "0500000001", "childIds": ["student_01", "student_02"]}"#
        client.responses["/data/students.json"] = Fixture.studentsJSON
        client.responses["/data/buses.json"] = Fixture.collection(["bus_1": Fixture.busJSON(primary: "driver_1")])
        client.responses["/data/drivers/driver_1.json"] = #"{"code": "1001", "name": "سالم العتيبي", "phone": "0500000901"}"#
        client.responses["/data/schools/school_1.json"] = #"{"name": "الابتدائية الأولى"}"#
        client.responses["/data/stops.json"] = #"{"stop_10": {"name": "حي الندى"}, "stop_01": {"name": "حي الياسمين"}}"#
        family = FamilyViewModel(parentId: "parent_01",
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
        history = HistoryViewModel()
        await family.loadReferenceData()
    }

    // تبديل الفترة يغيّر عدد الأيام المحسوبة فعليًا — مو بس اسم الزر
    func testPeriodPickerActuallyChangesNumberOfDays() async {
        await family.refresh()
        history.selectedPeriod = .week
        XCTAssertEqual(history.days(for: family).count, 7, "الأسبوع = ٧ أيام")
        history.selectedPeriod = .month
        XCTAssertEqual(history.days(for: family).count, 30, "الشهر = ٣٠ يوم")
    }

    // يوم فيه بلاغ غياب لأول طفل يظهر "غياب" بدل رحلتين — من /absences الحقيقية
    func testAbsentDayShowsAbsenceInsteadOfTrips() async {
        client.responses["/absences.json"] = Fixture.collection([
            "a1": Fixture.absenceJSON(studentId: "student_01", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds)
        ])
        await family.refresh()
        let today = history.days(for: family).first
        XCTAssertEqual(today?.trips.map(\.status), [.absent])
        XCTAssertEqual(today?.trips.first?.label, "اليوم كامل")
    }

    // يوم فيه مرور كامل (ركب ونزل ودخل) يظهر رحلة "الذهاب" مكتملة بالأوقات الحقيقية من /checkpoints
    func testDayWithFullMorningPassesShowsCompletedTrip() async {
        let now = Fixture.nowMilliseconds
        client.responses["/checkpoints.json"] = Fixture.collection([
            "p1": Fixture.passJSON(student: "student_01", "busDoor", "in", timestamp: now - 2 * 60_000),      // ركب
            "p2": Fixture.passJSON(student: "student_01", "busDoor", "out", timestamp: now - 60_000),          // نزل
            "p3": Fixture.passJSON(student: "student_01", "schoolGate", "in", timestamp: now)                  // دخل المدرسة
        ])
        await family.refresh()
        let morning = history.days(for: family).first?.trips.first
        XCTAssertEqual(morning?.label, "الذهاب")
        XCTAssertEqual(morning?.status, .done, "وصل المدرسة = الرحلة اكتملت")
    }

    // بدون أي مرور أو غياب اليوم = الرحلتان ما بدأتا بعد
    func testDayWithNoDataShowsPendingTrips() async {
        await family.refresh()
        let today = history.days(for: family).first
        XCTAssertEqual(today?.trips.map(\.status), [.pending, .pending])
        XCTAssertEqual(today?.trips.map(\.value), ["لم تبدأ بعد", "لم تبدأ بعد"])
    }
}
