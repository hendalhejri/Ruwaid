import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// منطق نقاط التفتيش البحت: استنتاج المكان، الاتجاه من الهوائيين، المهل والتصعيد ومين يستقبل
@MainActor
final class CheckpointLogicTests: XCTestCase {
    private let resolver = StudentLocationResolver()

    // مرور جاهز للاختبار (الوقت بالدقائق من بداية اليوم الحين)
    private func pass(_ id: String, _ checkpoint: CheckpointKind, _ direction: PassDirection,
                      student: String = "s1", minute: Double) -> IdentifiedCheckpointPass {
        let base = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970 * 1000 + 60_000   // بعد منتصف الليل بدقيقة
        return IdentifiedCheckpointPass(id: id, record: CheckpointPass(studentId: student, checkpoint: checkpoint, direction: direction,
                                                                       busId: "bus_1", schoolId: "school_1",
                                                                       timestamp: base + minute * 60_000))
    }

    // MARK: - استنتاج المكان

    func testFullDayChainEndsAtHome() {
        let passes = [
            pass("p1", .busDoor, .in, minute: 1),       // ركب
            pass("p2", .busDoor, .out, minute: 2),      // نزل
            pass("p3", .schoolGate, .in, minute: 3),    // دخل المدرسة
            pass("p4", .schoolGate, .out, minute: 4),   // طلع
            pass("p5", .busDoor, .in, minute: 5),       // ركب للعودة
            pass("p6", .busDoor, .out, minute: 6)       // وصل البيت
        ]
        let timeline = resolver.timeline(of: "s1", passes: passes.shuffled(), day: DayFormatter.today)   // الترتيب من الوقت مو من المصفوفة
        XCTAssertEqual(timeline.transitions.map(\.to), [.onBus(.toSchool), .offBus, .atSchool, .offSchool, .onBus(.toHome), .home])
        XCTAssertEqual(timeline.location, .home)
        XCTAssertTrue(timeline.anomalyPassIds.isEmpty)
    }

    func testUnexpectedReadDoesNotChangeLocation() {
        let passes = [
            pass("p1", .busDoor, .out, minute: 1),      // طالع من الباص وهو في البيت ✗
            pass("p2", .busDoor, .in, minute: 2),       // ركب ✓
            pass("p3", .schoolGate, .in, minute: 3)     // دخل المدرسة وهو داخل الباص ✗
        ]
        let timeline = resolver.timeline(of: "s1", passes: passes, day: DayFormatter.today)
        XCTAssertEqual(timeline.location, .onBus(.toSchool), "القراءات الغريبة ما تغيّر المكان")
        XCTAssertEqual(timeline.anomalyPassIds, ["p1", "p3"])
    }

    func testBusDoorOutMeansOffBusInMorningAndHomeInAfternoon() {
        XCTAssertEqual(resolver.nextLocation(from: .onBus(.toSchool), checkpoint: .busDoor, direction: .out), .offBus)
        XCTAssertEqual(resolver.nextLocation(from: .onBus(.toHome), checkpoint: .busDoor, direction: .out), .home)
    }

    func testOtherStudentsAndOtherDaysAreIgnored() {
        let yesterday = IdentifiedCheckpointPass(id: "old", record: CheckpointPass(studentId: "s1", checkpoint: .busDoor, direction: .in,
                                                                                    busId: "bus_1", schoolId: nil,
                                                                                    timestamp: Fixture.yesterdayMilliseconds))
        let passes = [yesterday, pass("p1", .busDoor, .in, student: "s2", minute: 1)]
        XCTAssertEqual(resolver.timeline(of: "s1", passes: passes, day: DayFormatter.today), .startOfDay, "كل يوم يبدأ من البيت")
    }

    // MARK: - الاتجاه من الهوائيين

    func testOuterThenInnerIsInAndInnerThenOuterIsOut() {
        let detector = PassDirectionDetector(window: 4)
        let reads = [AntennaRead(studentId: "a", antenna: .outer, time: 0), AntennaRead(studentId: "a", antenna: .inner, time: 1),
                     AntennaRead(studentId: "a", antenna: .inner, time: 20), AntennaRead(studentId: "a", antenna: .outer, time: 22)]
        XCTAssertEqual(detector.passes(from: reads).map(\.direction), [.in, .out])
    }

    func testTwoStudentsPassingTogetherAreCountedSeparately() {
        let detector = PassDirectionDetector(window: 4)
        // سلمان داخل ودانة طالعة في نفس اللحظة، والقراءات متداخلة
        let reads = [AntennaRead(studentId: "salman", antenna: .outer, time: 0.0),
                     AntennaRead(studentId: "dana", antenna: .inner, time: 0.2),
                     AntennaRead(studentId: "salman", antenna: .inner, time: 0.9),
                     AntennaRead(studentId: "dana", antenna: .outer, time: 1.1)]
        XCTAssertEqual(detector.passes(from: reads), [DetectedPass(studentId: "salman", direction: .in, time: 0.9),
                                                      DetectedPass(studentId: "dana", direction: .out, time: 1.1)])
    }

    func testSecondAntennaAfterWindowIsNotAPass() {
        let detector = PassDirectionDetector(window: 4)
        let reads = [AntennaRead(studentId: "a", antenna: .outer, time: 0), AntennaRead(studentId: "a", antenna: .inner, time: 5)]
        XCTAssertTrue(detector.passes(from: reads).isEmpty, "بعد ٤ ثواني = مرور غير مكتمل")
    }

    // MARK: - المهل والتصعيد

    private let policy = CheckpointAlertPolicy(escalationTimeout: 120, missedEntryTimeout: 600, missedBoardingTimeout: 600)

    private func timeline(endingAt location: StudentLocation, passId: String, minutesAgo: Double) -> LocationTimeline {
        let time = Fixture.nowMilliseconds - minutesAgo * 60_000
        let transition = LocationTransition(passId: passId, checkpoint: .busDoor, direction: .out, from: .onBus(.toSchool), to: location, timestamp: time)
        return LocationTimeline(location: location, transitions: [transition], anomalyPassIds: [])
    }

    func testMissedSchoolEntryOnlyAfterTimeoutAndOnlyOnce() {
        let early = ["s1": timeline(endingAt: .offBus, passId: "p1", minutesAgo: 5)]
        XCTAssertTrue(policy.missedCheckpointAlerts(timelines: early, studentBus: [:], now: Date(), existingEventIds: []).isEmpty, "قبل ١٠ دقائق")
        let late = ["s1": timeline(endingAt: .offBus, passId: "p1", minutesAgo: 11)]
        let due = policy.missedCheckpointAlerts(timelines: late, studentBus: ["s1": "bus_1"], now: Date(), existingEventIds: [])
        XCTAssertEqual(due, [DueAlert(eventId: "missedSchoolEntry_p1", type: .missedSchoolEntry, studentId: "s1", busId: "bus_1", causeEventId: "p1")])
        XCTAssertTrue(policy.missedCheckpointAlerts(timelines: late, studentBus: [:], now: Date(), existingEventIds: ["missedSchoolEntry_p1"]).isEmpty,
                      "انكتب من قبل = ما يتكرر")
    }

    func testMissedBusBoardingAfterLeavingSchool() {
        let due = policy.missedCheckpointAlerts(timelines: ["s1": timeline(endingAt: .offSchool, passId: "p9", minutesAgo: 12)],
                                                studentBus: [:], now: Date(), existingEventIds: [])
        XCTAssertEqual(due.map(\.type), [.missedBusBoarding])
    }

    private func leftOnBus(_ id: String, student: String, minutesAgo: Double, resolved: Bool = false) -> IdentifiedTripEvent {
        IdentifiedTripEvent(id: id, record: TripEventRecord(type: .childLeftOnBus, studentId: student, busId: "bus_1", stopId: nil,
                                                            timestamp: Fixture.nowMilliseconds - minutesAgo * 60_000,
                                                            resolvedAt: resolved ? Fixture.nowMilliseconds : nil))
    }

    func testEscalationAfterTimeoutUnlessResolvedOrAlreadyEscalated() {
        let events = [leftOnBus("e1", student: "s1", minutesAgo: 1),                    // لسا داخل المهلة
                      leftOnBus("e2", student: "s1", minutesAgo: 3),                    // ✓ يتصعّد
                      leftOnBus("e3", student: "s1", minutesAgo: 3, resolved: true)]    // السائق تحقق
        XCTAssertEqual(policy.escalations(events: events, now: Date()).map(\.eventId), ["e2_escalated"])
        let alreadyEscalated = events + [IdentifiedTripEvent(id: "e2_escalated", record: TripEventRecord(type: .childLeftOnBusEscalated, studentId: "s1",
                                                                                                         busId: "bus_1", stopId: nil, timestamp: 0))]
        XCTAssertTrue(policy.escalations(events: alreadyEscalated, now: Date()).isEmpty)
    }

    func testWhoReceivesEachAlert() {
        func record(_ type: TripEventType, student: String = "s1") -> TripEventRecord {
            TripEventRecord(type: type, studentId: student, busId: "bus_1", stopId: nil, timestamp: 0)
        }
        XCTAssertEqual(CheckpointAlertPolicy.audience(for: record(.childLeftOnBus)), [.driver], "السائق أول")
        XCTAssertEqual(CheckpointAlertPolicy.audience(for: record(.childLeftOnBusEscalated)), [.school, .parent], "طالب معروف")
        XCTAssertEqual(CheckpointAlertPolicy.audience(for: record(.childLeftOnBusEscalated, student: CheckpointAlertPolicy.unknownStudentId)), [.school],
                       "وزن بدون طالب معروف = المدرسة فقط")
        XCTAssertEqual(CheckpointAlertPolicy.audience(for: record(.anomaly)), [.driver, .school])
        XCTAssertEqual(CheckpointAlertPolicy.audience(for: record(.missedSchoolEntry)), [.parent, .school])
    }
}
