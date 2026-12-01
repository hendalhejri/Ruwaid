import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// "بدء يوم جديد": يمسح البيانات التشغيلية بس، ويرجّع كل الطلاب للبيت
@MainActor
final class DemoDayResetTests: XCTestCase {

    func testResetClearsOnlyOperationalDataAndSendsEveryoneHome() async throws {
        let client = FakeFirebaseClient()
        client.responses["/data/students.json"] = Fixture.studentsJSON
        let service = DemoDayResetService(client: client, studentDirectory: FirebaseStudentService(client: client))

        let count = try await service.startNewDay()

        let deleted = Set(client.sentRequests.filter { $0.method == .delete }.map(\.path))
        XCTAssertEqual(deleted, ["/checkpoints.json", "/events.json", "/busState.json"], "التشغيلية فقط")
        XCTAssertEqual(count, 4)
        let statusWrites = client.sentRequests.filter { $0.path.hasPrefix("/data/students/") }
        XCTAssertEqual(statusWrites.count, 4, "كل الطلاب")
        XCTAssertTrue(statusWrites.allSatisfy { $0.method == .patch && $0.body["status"] as? String == "home" })
        XCTAssertTrue(statusWrites.allSatisfy { $0.body["statusDay"] as? String == DayFormatter.today }, "حالة اليوم")
        let touched = Set(client.sentRequests.map(\.path))
        XCTAssertFalse(touched.contains { $0.hasPrefix("/absences") || $0.hasPrefix("/trip") || $0 == "/data.json" },
                       "ما يلمس /absences ولا /trip ولا /data كاملة")
        XCTAssertFalse(client.sentRequests.contains { $0.method == .delete && $0.path.hasPrefix("/data") }, "ما يحذف شي من /data")
    }
}
