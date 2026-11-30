import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// لوحة المدرسة: تنبيهات "طفل داخل الحافلة" اليوم لكل الحافلات بأسماء /data/students
@MainActor
final class SchoolAlertsViewModelTests: XCTestCase {

    func testSchoolSeesTodaysUrgentEventsForAllBusesWithRealNames() async {
        let client = FakeFirebaseClient()
        client.responses["/data/students.json"] = Fixture.studentsJSON
        client.responses["/data/buses.json"] = Fixture.collection([
            "bus_1": Fixture.busJSON(primary: "driver_1"),
            "bus_2": Fixture.busJSON(primary: "driver_2")
        ])
        client.responses["/events.json"] = Fixture.collection([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds),
            "e2": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_03", busId: "bus_2", timestamp: Fixture.nowMilliseconds + 1),
            "e3": Fixture.eventJSON(type: "busApproaching", studentId: "student_02", busId: "bus_1", timestamp: Fixture.nowMilliseconds + 2),        // مو عاجل
            "e4": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_02", busId: "bus_1", timestamp: Fixture.yesterdayMilliseconds) // أمس
        ])
        let viewModel = SchoolAlertsViewModel(eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                              studentDirectory: FirebaseStudentService(client: client),
                                              driverDirectory: FirebaseDriverService(client: client),
                                              errorLogger: RecordingLogger())
        await viewModel.refresh()

        XCTAssertEqual(viewModel.alerts.map(\.title),
                       ["⚠️ تنبيه عاجل: مها الدوسري ما زالت داخل الحافلة بعد انتهاء الرحلة",
                        "⚠️ تنبيه عاجل: سلمان العبدالله ما زال داخل الحافلة بعد انتهاء الرحلة"],
                       "كل الحافلات، اليوم فقط، العاجل فقط، الأحدث أول")
        XCTAssertEqual(viewModel.alerts.first?.detail, "حافلة plate-driver_2 · رُصد بعد نهاية الرحلة")
    }
}
