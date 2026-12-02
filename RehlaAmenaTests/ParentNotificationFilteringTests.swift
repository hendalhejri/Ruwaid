import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// ولي الأمر يوصله: مرور أطفاله (ركب، نزل، دخل...) والتنبيهات اللي تخصه — لأطفاله فقط
@MainActor
final class ParentNotificationFilteringTests: XCTestCase {
    private var client: FakeFirebaseClient!
    private var notifier: RecordingNotifier!
    private var viewModel: NotificationsViewModel!

    override func setUp() async throws {
        client = FakeFirebaseClient()
        notifier = RecordingNotifier()
        client.responses["/data/students/student_01.json"] = #"{"name": "سلمان العبدالله", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_10", "gender": "ذكر"}"#
        client.responses["/data/students/student_02.json"] = #"{"name": "دانة العبدالله", "parentId": "parent_01", "busId": "bus_1", "stopId": "stop_01", "gender": "أنثى"}"#
        client.responses["/data/students/student_07.json"] = #"{"name": "لمى الزهراني", "parentId": "parent_04", "busId": "bus_1", "stopId": "stop_10", "gender": "أنثى"}"#
        viewModel = NotificationsViewModel(eventFeed: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()),
                                           studentDirectory: FirebaseStudentService(client: client),
                                           notifier: notifier,
                                           errorLogger: RecordingLogger(),
                                           parentId: "parent_01",
                                           checkpointLog: FirebaseCheckpointService(client: client),
                                           passCursor: InMemoryCursorStore())
        await viewModel.processNewEvents()              // أول دورة: المؤشرات تبدأ (القديم ما ينبّه)
        await viewModel.processNewPasses()
    }

    private func publishEvents(_ events: [String: String]) async {
        client.responses["/events.json"] = Fixture.collection(events)
        await viewModel.processNewEvents()
    }

    private func publishPasses(_ passes: [String: String]) async {
        client.responses["/checkpoints.json"] = Fixture.collection(passes)
        await viewModel.processNewPasses()
    }

    // MARK: - المرور

    func testParentIsNotifiedOfOwnChildrensPassesWithGender() async {
        let now = Fixture.nowMilliseconds
        await publishPasses([
            "p1": Fixture.passJSON(student: "student_02", "busDoor", "in", timestamp: now),          // دانة ركبت ✓
            "p2": Fixture.passJSON(student: "student_07", "busDoor", "in", timestamp: now + 1),      // لمى: طفل غيري ✗
            "p3": Fixture.passJSON(student: "student_02", "busDoor", "out", timestamp: now + 2),     // دانة نزلت ✓
            "p4": Fixture.passJSON(student: "student_02", "schoolGate", "in", timestamp: now + 3)    // دانة دخلت ✓
        ])
        XCTAssertEqual(notifier.sent.map(\.body),
                       ["ركبت دانة العبدالله الباص", "نزلت دانة العبدالله من الباص", "دخلت دانة العبدالله المدرسة"])
    }

    func testUnexpectedPassIsNotSentToParent() async {
        await publishPasses(["p1": Fixture.passJSON(student: "student_01", "schoolGate", "out", timestamp: Fixture.nowMilliseconds)])   // طالع من المدرسة وهو في البيت
        XCTAssertTrue(notifier.sent.isEmpty, "القراءة غير المتوقعة للسائق والمدرسة، مو لولي الأمر")
    }

    // MARK: - التنبيهات

    func testChildLeftOnBusGoesToDriverFirstButEscalationReachesParent() async {
        let now = Fixture.nowMilliseconds
        await publishEvents([
            "e1": Fixture.eventJSON(type: "childLeftOnBus", studentId: "student_01", busId: "bus_1", timestamp: now),             // للسائق فقط ✗
            "e1_escalated": Fixture.eventJSON(type: "childLeftOnBusEscalated", studentId: "student_01", busId: "bus_1", timestamp: now + 1)   // ✓
        ])
        XCTAssertEqual(notifier.sent.map(\.id), ["e1_escalated"])
        XCTAssertTrue(notifier.sent.first?.isUrgent ?? false)
    }

    func testMissedSchoolEntryReachesOnlyThatChildsParent() async {
        let now = Fixture.nowMilliseconds
        await publishEvents([
            "m1": Fixture.eventJSON(type: "missedSchoolEntry", studentId: "student_02", busId: "bus_1", timestamp: now),          // ✓
            "m2": Fixture.eventJSON(type: "missedSchoolEntry", studentId: "student_07", busId: "bus_1", timestamp: now + 1)       // طفل غيري ✗
        ])
        XCTAssertEqual(notifier.sent.map(\.body), ["نزلت دانة العبدالله من الباص ولم تدخل المدرسة"])
    }

    func testAnomalyIsNotSentToParent() async {
        await publishEvents(["a1": Fixture.eventJSON(type: "anomaly", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds)])
        XCTAssertTrue(notifier.sent.isEmpty)
    }

    func testSameEventIsNotNotifiedTwice() async {
        let event = ["m1": Fixture.eventJSON(type: "missedBusBoarding", studentId: "student_01", busId: "bus_1", timestamp: Fixture.nowMilliseconds)]
        await publishEvents(event)
        await publishEvents(event)                      // نفس الحدث في الفحص الجاي
        XCTAssertEqual(notifier.sent.count, 1)
    }

    func testLateArrivalIsNotifiedToParent() async {
        await publishEvents(["m1_resolved": Fixture.eventJSON(type: "lateSchoolEntry", studentId: "student_01", busId: "bus_1",
                                                              timestamp: Fixture.nowMilliseconds, causeEventId: "m1", lateMinutes: 3)])
        XCTAssertEqual(notifier.sent.map(\.body), ["✅ وصل سلمان العبدالله المدرسة (متأخر ٣ دقائق)"])
        XCTAssertEqual(notifier.sent.first?.isUrgent, false, "خبر مطمئن")
    }
}
