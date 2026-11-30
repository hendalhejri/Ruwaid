import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// ولي الأمر يوصله تنبيه لأطفاله فقط — نختبر NotificationsViewModel الحقيقي فوق Firebase وهمي
@MainActor
final class ParentNotificationFilteringTests: XCTestCase {
    private var client: FakeFirebaseClient!
    private var notifier: RecordingNotifier!
    private var viewModel: NotificationsViewModel!

    override func setUp() async throws {
        client = FakeFirebaseClient()
        notifier = RecordingNotifier()
        client.responses["/data/students/student_01.json"] = #"{"name": "سلمان العبدالله", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_10", "grade": 2}"#
        client.responses["/data/students/student_07.json"] = #"{"name": "لمى الزهراني", "parentId": "parent_04", "busId": "bus_1", "stopId": "stop_10", "grade": 1}"#
        viewModel = NotificationsViewModel(eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                           studentDirectory: FirebaseStudentService(client: client),
                                           notifier: notifier,
                                           errorLogger: RecordingLogger(),
                                           parentId: "parent_01")
        await viewModel.processNewEvents()              // أول دورة: المؤشر يبدأ (القديم ما ينبّه)
    }

    private func publish(_ events: [String: String]) async {
        client.responses["/events.json"] = Fixture.collection(events)
        await viewModel.processNewEvents()
    }

    func testParentIsNotifiedOnlyForOwnChildren() async {
        let now = Fixture.nowMilliseconds
        await publish([
            "e1": Fixture.eventJSON(type: "boarded", studentId: "student_01", busId: "bus_1", timestamp: now),       // طفلي ✓
            "e2": Fixture.eventJSON(type: "boarded", studentId: "student_07", busId: "bus_1", timestamp: now + 1)    // طفل غيري ✗
        ])
        XCTAssertEqual(notifier.sent.map(\.id), ["e1"])
        XCTAssertEqual(notifier.sent.first?.body, "ركب سلمان العبدالله الحافلة")
    }

    func testAllEventTypesReachParentWithUrgentOnlyForChildLeftOnBus() async {
        let now = Fixture.nowMilliseconds
        let types = ["boarded", "droppedAtSchool", "droppedAtHome", "busApproaching", "childLeftOnBus"]
        var events: [String: String] = [:]
        for (index, type) in types.enumerated() {
            events["e\(index)"] = Fixture.eventJSON(type: type, studentId: "student_01", busId: "bus_1", timestamp: now + Double(index))
        }
        await publish(events)

        XCTAssertEqual(notifier.sent.count, types.count, "كل الأنواع توصل لولي الأمر")
        XCTAssertEqual(notifier.sent.filter(\.isUrgent).map(\.id), ["e4"], "العاجل هو childLeftOnBus فقط")
    }

    func testSameEventIsNotNotifiedTwice() async {
        let event = ["e1": Fixture.eventJSON(type: "droppedAtSchool", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds)]
        await publish(event)
        await publish(event)                            // نفس الحدث في الفحص الجاي
        XCTAssertEqual(notifier.sent.count, 1)
    }

    func testUnknownStudentIsSkipped() async {
        await publish(["e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "unknown", busId: "bus_1", timestamp: Fixture.nowMilliseconds)])
        XCTAssertTrue(notifier.sent.isEmpty, "طالب مو موجود في /data/students ما يخص ولي الأمر")
    }
}
