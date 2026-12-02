import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// تسجيل المرور (صحيح / غير متوقع) وكتابة التنبيهات المستحقة مرة وحدة
@MainActor
final class CheckpointServicesTests: XCTestCase {
    private var client: FakeFirebaseClient!

    override func setUp() async throws {
        client = FakeFirebaseClient()
    }

    private func recorder() -> CheckpointRecorder {
        CheckpointRecorder(log: FirebaseCheckpointService(client: client),
                           events: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                           client: client)
    }

    private func newPass(_ checkpoint: CheckpointKind, _ direction: PassDirection) -> NewCheckpointPass {
        NewCheckpointPass(studentId: "student_01", checkpoint: checkpoint, direction: direction, busId: "bus_1", schoolId: "school_1")
    }

    func testValidPassIsRecordedAndMirrorsStatus() async throws {
        let outcome = try await recorder().record(newPass(.busDoor, .in))      // في البيت → ركب
        XCTAssertEqual(outcome, .moved(to: .onBus))
        XCTAssertTrue(client.sentRequests.contains { $0.path == "/checkpoints.json" && $0.method == .post })
        let status = client.sentRequests.first { $0.path == "/data/students/student_01.json" }
        XCTAssertEqual(status?.body["status"] as? String, "onBus")
        XCTAssertEqual(status?.body["statusDay"] as? String, DayFormatter.today, "ESP32 يعرف إنها حالة اليوم")
        XCTAssertNil(status?.body["tripLeg"], "الاتجاه صار داخل status نفسه (onBus / onBusReturn)")
    }

    func testUnexpectedPassWritesAnomalyAndKeepsStatus() async throws {
        let outcome = try await recorder().record(newPass(.schoolGate, .in))   // دخل المدرسة وهو في البيت ✗
        XCTAssertEqual(outcome, .anomaly)
        XCTAssertTrue(client.sentRequests.contains { $0.path == "/checkpoints.json" }, "المرور الخام ينحفظ دائمًا")
        let anomaly = client.sentRequests.first { $0.path == "/events.json" }
        XCTAssertEqual(anomaly?.body["type"] as? String, "anomaly")
        XCTAssertEqual(anomaly?.body["checkpoint"] as? String, "schoolGate")
        XCTAssertFalse(client.sentRequests.contains { $0.path == "/data/students/student_01.json" }, "الحالة ما تتغير")
    }

    func testDueEscalationIsWrittenOnceWithDeterministicKey() async throws {
        let writer = DerivedAlertWriter(publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                        policy: CheckpointAlertPolicy(escalationTimeout: 60, missedEntryTimeout: 600, missedBoardingTimeout: 600))
        let leftOnBus = IdentifiedTripEvent(id: "e1", record: TripEventRecord(type: .childLeftOnBus, studentId: "student_01", busId: "bus_1",
                                                                              stopId: nil, timestamp: Fixture.nowMilliseconds - 120_000))
        for _ in 0..<2 {                                                          // جهازين لاحظوا نفس الشي
            try await writer.writeDueAlerts(passes: [], events: [leftOnBus], studentIds: [], studentBus: [:], now: Date())
        }
        let escalations = client.sentRequests.filter { $0.path == "/events/e1_escalated.json" }
        XCTAssertEqual(escalations.count, 1, "ينكتب مرة وحدة")
        XCTAssertEqual(escalations.first?.body["type"] as? String, "childLeftOnBusEscalated")
        XCTAssertEqual(escalations.first?.body["causeEventId"] as? String, "e1")
    }

    func testLateEntryWritesArrivalOnceAndResolvesMissedAlert() async throws {
        let writer = DerivedAlertWriter(publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()))
        let start = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 * 1000 + 60_000
        func pass(_ id: String, _ checkpoint: CheckpointKind, _ direction: PassDirection, minute: Double) -> IdentifiedCheckpointPass {
            IdentifiedCheckpointPass(id: id, record: CheckpointPass(studentId: "student_01", checkpoint: checkpoint, direction: direction,
                                                                    busId: "bus_1", schoolId: "school_1", timestamp: start + minute * 60_000))
        }
        let passes = [pass("p1", .busDoor, .in, minute: 0), pass("p2", .busDoor, .out, minute: 1), pass("p3", .schoolGate, .in, minute: 6)]
        let missed = IdentifiedTripEvent(id: "missedSchoolEntry_p2",
                                         record: TripEventRecord(type: .missedSchoolEntry, studentId: "student_01", busId: "bus_1", stopId: nil,
                                                                 timestamp: start + 120_000, causeEventId: "p2"))
        for _ in 0..<2 {                                                          // جهازين لاحظوا نفس الشي
            try await writer.writeDueAlerts(passes: passes, events: [missed], studentIds: ["student_01"], studentBus: [:], now: Date())
        }
        let arrivals = client.sentRequests.filter { $0.path == "/events/missedSchoolEntry_p2_resolved.json" }
        XCTAssertEqual(arrivals.count, 1, "تنبيه الوصول ينكتب مرة وحدة")
        XCTAssertEqual(arrivals.first?.body["type"] as? String, "lateSchoolEntry")
        XCTAssertEqual(arrivals.first?.body["lateMinutes"] as? Int, 5)
        XCTAssertEqual(arrivals.first?.body["causeEventId"] as? String, "missedSchoolEntry_p2")
        let resolve = client.sentRequests.first { $0.path == "/events/missedSchoolEntry_p2.json" && $0.method == .patch }
        XCTAssertNotNil(resolve?.body["resolvedAt"], "التنبيه القديم: تم الحل")
        XCTAssertFalse(client.sentRequests.contains { $0.path.hasPrefix("/events/missedSchoolEntry_p3") }, "دخل المدرسة = ما فيه تنبيه مهلة جديد")
    }
}
