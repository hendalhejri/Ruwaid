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
        XCTAssertEqual(timeline.transitions.map(\.to), [.onBus, .offBus, .atSchool, .offSchool, .onBusReturn, .home])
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
        XCTAssertEqual(timeline.location, .onBus, "القراءات الغريبة ما تغيّر المكان")
        XCTAssertEqual(timeline.anomalyPassIds, ["p1", "p3"])
    }

    // كل خانات الجدول: ٦ أماكن × نقطتين × اتجاهين = ٢٤ — الجدول المتوقع مكتوب هنا مستقل عن كود التطبيق
    // وهو نفسه جدول TRANSITIONS في ESP32/Wokwi/sketch.ino
    func testTransitionTableCoversEveryCell() {
        let expected: [String: StudentLocation] = [
            "home|busDoor|in": .onBus,                 // ذهاب: ركب
            "onBus|busDoor|out": .offBus,              // ذهاب: نزل
            "offBus|schoolGate|in": .atSchool,         // ذهاب: دخل المدرسة
            "atSchool|schoolGate|out": .offSchool,     // عودة: طلع من المدرسة
            "offSchool|busDoor|in": .onBusReturn,      // عودة: ركب
            "onBusReturn|busDoor|out": .home           // عودة: وصل البيت
        ]
        var checked = 0
        for location in StudentLocation.allCases {
            for checkpoint in CheckpointKind.allCases {
                for direction in [PassDirection.in, .out] {
                    let key = "\(location)|\(checkpoint.rawValue)|\(direction.rawValue)"
                    XCTAssertEqual(resolver.nextLocation(from: location, checkpoint: checkpoint, direction: direction), expected[key],
                                   "الخانة \(key): المسموح ينقل للمكان الصحيح، وغيره nil (anomaly)")
                    checked += 1
                }
            }
        }
        XCTAssertEqual(checked, 24, "كل الخانات")
        XCTAssertEqual(StudentLocationResolver.transitions.count, 6, "ستة انتقالات مسموحة بس")
    }

    func testOffBusThenBusDoorInIsAnomalyNotReturnTrip() {
        // البلاغ: ESP32 قبلها كرحلة عودة والتطبيق رفضها — لازم يدخل المدرسة أول
        XCTAssertNil(resolver.nextLocation(from: .offBus, checkpoint: .busDoor, direction: .in))
        let timeline = resolver.timeline(of: "s1", passes: [pass("p1", .busDoor, .in, minute: 1), pass("p2", .busDoor, .out, minute: 2),
                                                             pass("p3", .busDoor, .in, minute: 3)], day: DayFormatter.today)
        XCTAssertEqual(timeline.location, .offBus)
        XCTAssertEqual(timeline.anomalyPassIds, ["p3"])
        XCTAssertFalse(timeline.isOnReturnLeg)
    }

    func testBusDoorOutMeansOffBusInMorningAndHomeInAfternoon() {
        XCTAssertEqual(resolver.nextLocation(from: .onBus, checkpoint: .busDoor, direction: .out), .offBus)
        XCTAssertEqual(resolver.nextLocation(from: .onBusReturn, checkpoint: .busDoor, direction: .out), .home)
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
        let transition = LocationTransition(passId: passId, checkpoint: .busDoor, direction: .out, from: .onBus, to: location, timestamp: time)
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

    // MARK: - وصل متأخر (يحل تنبيه المهلة)

    private func missed(_ type: TripEventType, causePass: String, resolved: Bool = false) -> IdentifiedTripEvent {
        IdentifiedTripEvent(id: "\(type.rawValue)_\(causePass)",
                            record: TripEventRecord(type: type, studentId: "s1", busId: "bus_1", stopId: nil, timestamp: Fixture.nowMilliseconds,
                                                    causeEventId: causePass, resolvedAt: resolved ? Fixture.nowMilliseconds : nil))
    }

    private func todayTimeline(_ passes: [IdentifiedCheckpointPass]) -> [String: LocationTimeline] {
        ["s1": StudentLocationResolver().timeline(of: "s1", passes: passes, day: DayFormatter.today)]
    }

    func testSchoolEntryAfterMissedAlertResolvesIt() {
        let gotOff = [pass("p1", .busDoor, .in, minute: 0), pass("p2", .busDoor, .out, minute: 1)]
        let alert = missed(.missedSchoolEntry, causePass: "p2")
        XCTAssertTrue(policy.lateResolutions(timelines: todayTimeline(gotOff), events: [alert]).isEmpty, "ما دخل للحين = التنبيه باقي")

        let entered = gotOff + [pass("p3", .schoolGate, .in, minute: 4)]
        XCTAssertEqual(policy.lateResolutions(timelines: todayTimeline(entered), events: [alert]),
                       [DueAlert(eventId: "missedSchoolEntry_p2_resolved", type: .lateSchoolEntry, studentId: "s1", busId: "bus_1",
                                 causeEventId: "missedSchoolEntry_p2", lateMinutes: 3)], "دخل بعد ٣ دقائق من النزول")
        XCTAssertEqual(CheckpointAlertPolicy.resolvedEventIds(in: [alert]), [], "قبل الحل")
    }

    func testAlreadyResolvedAlertIsNotResolvedAgain() {
        let passes = [pass("p1", .busDoor, .in, minute: 0), pass("p2", .busDoor, .out, minute: 1), pass("p3", .schoolGate, .in, minute: 4)]
        XCTAssertTrue(policy.lateResolutions(timelines: todayTimeline(passes), events: [missed(.missedSchoolEntry, causePass: "p2", resolved: true)]).isEmpty)
    }

    func testBoardingAfterMissedBoardingResolvesIt() {
        let passes = [pass("p1", .busDoor, .in, minute: 0), pass("p2", .busDoor, .out, minute: 1), pass("p3", .schoolGate, .in, minute: 2),
                      pass("p4", .schoolGate, .out, minute: 300), pass("p5", .busDoor, .in, minute: 312)]
        let due = policy.lateResolutions(timelines: todayTimeline(passes), events: [missed(.missedBusBoarding, causePass: "p4")])
        XCTAssertEqual(due.map(\.type), [.lateBusBoarding])
        XCTAssertEqual(due.first?.lateMinutes, 12)
        XCTAssertEqual(due.first?.resolvesEventId, "missedBusBoarding_p4", "يحل التنبيه القديم")
    }

    func testResolvedIdsComeFromResolvedAtOrLateArrivalEvent() {
        let late = IdentifiedTripEvent(id: "m2_resolved", record: TripEventRecord(type: .lateSchoolEntry, studentId: "s1", busId: nil, stopId: nil,
                                                                                  timestamp: 0, causeEventId: "m2", lateMinutes: 3))
        let resolved = missed(.missedSchoolEntry, causePass: "p9", resolved: true)
        XCTAssertEqual(CheckpointAlertPolicy.resolvedEventIds(in: [late, resolved]), ["m2", "missedSchoolEntry_p9"])
    }

    func testLateArrivalMessagesAreGenderedWithMinutes() {
        XCTAssertEqual(TripEventType.lateSchoolEntry.notificationMessage(childName: "سلمان", lateMinutes: 3), "✅ وصل سلمان المدرسة (متأخر ٣ دقائق)")
        XCTAssertEqual(TripEventType.lateBusBoarding.notificationMessage(childName: "دانة", isFemale: true, lateMinutes: 1),
                       "✅ ركبت دانة باص العودة (متأخرة دقيقة)")
        XCTAssertEqual(TripEventType.minutesText(2), "دقيقتين")
        XCTAssertEqual(TripEventType.minutesText(15), "١٥ دقيقة")
        XCTAssertEqual(CheckpointAlertPolicy.audience(for: TripEventRecord(type: .lateSchoolEntry, studentId: "s1", busId: nil, stopId: nil, timestamp: 0)),
                       [.parent, .school], "نفس اللي وصلهم تنبيه المهلة")
    }
}
