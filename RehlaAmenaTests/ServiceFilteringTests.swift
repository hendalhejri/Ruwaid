import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// الفلترة داخل الـ Services نفسها (مو في الواجهة) وقراءة صيغ Firebase المختلفة
@MainActor
final class ServiceFilteringTests: XCTestCase {
    private var client: FakeFirebaseClient!

    override func setUp() async throws {
        client = FakeFirebaseClient()
    }

    func testStudentServiceReturnsOnlyRequestedBus() async throws {
        client.responses["/data/students.json"] = Fixture.studentsJSON
        let students = try await FirebaseStudentService(client: client).students(onBus: "bus_2")
        XCTAssertEqual(Array(students.keys), ["student_03"])
    }

    func testAbsenceServiceFiltersByBusAndReturnsOnlyNewItems() async throws {
        let service = FirebaseAbsenceService(client: client, cursorStore: InMemoryCursorStore())
        _ = try await service.fetchAbsenceUpdate(forBus: "bus_1")                  // أول تشغيل: المؤشر يبدأ
        client.responses["/absences.json"] = Fixture.collection([
            "a1": Fixture.absenceJSON(studentId: "student_01", busId: "bus_1", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds),
            "a2": Fixture.absenceJSON(studentId: "student_03", busId: "bus_2", date: Fixture.day(0), createdAt: Fixture.nowMilliseconds)
        ])
        let first = try await service.fetchAbsenceUpdate(forBus: "bus_1")
        XCTAssertEqual(first.recent.map(\.id), ["a1"], "بلاغات حافلتي فقط")
        XCTAssertEqual(first.new.map(\.id), ["a1"])
        let second = try await service.fetchAbsenceUpdate(forBus: "bus_1")
        XCTAssertTrue(second.new.isEmpty, "نفس البلاغ ما يرجع جديد مرة ثانية")
    }

    func testDriverLookupByCodeAcceptsNumericCodeAndMissingBusId() async throws {
        client.responses["/data/drivers.json"] = Fixture.driversJSON
        let substitute = try await FirebaseDriverService(client: client).driver(withCode: "1004")
        XCTAssertEqual(substitute?.id, "driver_4", "code محفوظ رقم 1004 ولازم يطابق النص \"1004\"")
        XCTAssertEqual(substitute?.profile.isSubstitute, true)
        let missing = try await FirebaseDriverService(client: client).driver(withCode: "9999")
        XCTAssertNil(missing)
    }

    func testNewItemsFilterIgnoresHistoryOnFirstRun() {
        let filter = NewItemsFilter(cursorStore: InMemoryCursorStore())
        XCTAssertTrue(filter.newItems(from: [1.0, 2.0]) { $0 }.isEmpty, "أول تشغيل: القديم ما يطلع كتنبيهات")
        XCTAssertEqual(filter.newItems(from: [1.0, 2.0, 3.0]) { $0 }, [3.0], "بعدها: الأحدث فقط")
    }
}
