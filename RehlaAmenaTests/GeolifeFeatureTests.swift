import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// ميزات بيانات Geolife: الوقت المتوقع للوصول على المسار، تنبيه "الحافلة متأخرة"، وتنبيه اقتراب الحافلة من محطة
@MainActor
final class GeolifeFeatureTests: XCTestCase {

    // مسار بسيط: ٣ نقاط (إحداثيات بكين، بعيدة عمدًا عن MockData.schoolCoordinate في الرياض)
    // عشان نتأكد إن "المسافة المتبقية" تُحسب لآخر نقطة في المسار نفسه، مو لإحداثية المدرسة الثابتة
    private static let routeStart = TripPoint(time: Date(timeIntervalSince1970: 0), lat: 39.990, lng: 116.300)
    private static let routeMiddle = TripPoint(time: Date(timeIntervalSince1970: 600), lat: 39.995, lng: 116.300)
    private static let routeEnd = TripPoint(time: Date(timeIntervalSince1970: 1200), lat: 40.000, lng: 116.300)

    private func makeViewModel() -> LiveTripViewModel {
        LiveTripViewModel(tripService: FirebaseTripService(client: FakeFirebaseClient()),
                          errorLogger: RecordingLogger(),
                          routeLoader: { _ in FakeTripFileLoader(points: [Self.routeStart, Self.routeMiddle, Self.routeEnd]) })   // نفس المسار لكل اختيار
    }

    // MARK: - ETA على المسار

    func testRemainingDistanceFollowsRouteFromNearestPointNotStraightLine() {
        let viewModel = makeViewModel()
        viewModel.trip = LiveTrip(lat: Self.routeMiddle.lat, lng: Self.routeMiddle.lng)   // الباص عند النقطة الوسطى بالضبط
        let expected = GeoDistanceService().distanceInMeters(from: Self.routeMiddle, to: Self.routeEnd)
        XCTAssertEqual(viewModel.remainingDistanceMeters ?? -1, expected, accuracy: 1, "المتبقي = من أقرب نقطة على المسار لآخره، مو خط مستقيم لإحداثية ثابتة")
    }

    func testEtaMinutesUsesGeolifeAverageSpeedNotLiveGps() {
        let viewModel = makeViewModel()
        viewModel.trip = LiveTrip(lat: Self.routeMiddle.lat, lng: Self.routeMiddle.lng, speedKmh: 120)   // سرعة لحظية عالية؛ ما لازم تُستخدم
        let remainingKm = (GeoDistanceService().distanceInMeters(from: Self.routeMiddle, to: Self.routeEnd)) / 1000
        let expectedMinutes = max(1, Int(((remainingKm / Config.Geolife.averageSpeedKmh) * 60).rounded()))
        XCTAssertEqual(viewModel.etaMinutes, expectedMinutes, "مصدره: Geolife — الوقت من متوسط السرعة التاريخي مو السرعة اللحظية")
    }

    func testEtaMinutesIsNilWithoutRealGpsReading() {
        let viewModel = makeViewModel()
        XCTAssertNil(viewModel.remainingDistanceMeters)
        XCTAssertNil(viewModel.etaMinutes)
    }

    // MARK: - الحافلة متأخرة

    func testIsBusDelayedWhenElapsedExceedsP90Duration() {
        let viewModel = makeViewModel()
        viewModel.trip = LiveTrip(elapsedTripMinutes: Config.Geolife.p90DurationMinutes + 1)
        XCTAssertTrue(viewModel.isBusDelayed)
    }

    func testIsNotBusDelayedBeforeP90Duration() {
        let viewModel = makeViewModel()
        viewModel.trip = LiveTrip(elapsedTripMinutes: Config.Geolife.p90DurationMinutes - 1)
        XCTAssertFalse(viewModel.isBusDelayed)
    }

    func testIsNotBusDelayedBeforeTripStarts() {
        XCTAssertFalse(makeViewModel().isBusDelayed, "ما وصل elapsedTripMinutes بعد = الرحلة ما بدأت")
    }

    // MARK: - اقتراب الحافلة من محطة (منطق بحت)

    private let stops = ["stop_10": Stop(name: "حي الندى", lat: 24.810, lng: 46.665)]

    func testBusApproachingAlertWhenWithinRadius() {
        let busNearby = Coordinate(latitude: 24.8095, longitude: 46.665)   // أقل من ٥٠٠ م من stop_10
        let due = ProximityAlertPolicy().busApproachingAlerts(
            busCoordinate: busNearby, busId: "bus_1", stops: stops,
            studentStops: ["student_01": "stop_10"], studentBus: ["student_01": "bus_1"],
            day: "2026-12-07", existingEventIds: [])
        XCTAssertEqual(due.map(\.eventId), ["busApproaching_student_01_stop_10_2026-12-07"])
        XCTAssertEqual(due.first?.type, .busApproaching)
    }

    func testNoBusApproachingAlertOutsideRadius() {
        let busFar = Coordinate(latitude: 24.90, longitude: 46.665)   // بعيدة جدًا
        let due = ProximityAlertPolicy().busApproachingAlerts(
            busCoordinate: busFar, busId: "bus_1", stops: stops,
            studentStops: ["student_01": "stop_10"], studentBus: ["student_01": "bus_1"],
            day: "2026-12-07", existingEventIds: [])
        XCTAssertTrue(due.isEmpty)
    }

    func testNoBusApproachingAlertForStudentOnDifferentBus() {
        let busNearby = Coordinate(latitude: 24.8095, longitude: 46.665)
        let due = ProximityAlertPolicy().busApproachingAlerts(
            busCoordinate: busNearby, busId: "bus_1", stops: stops,
            studentStops: ["student_03": "stop_10"], studentBus: ["student_03": "bus_2"],   // حافلة ثانية
            day: "2026-12-07", existingEventIds: [])
        XCTAssertTrue(due.isEmpty)
    }

    func testNoBusApproachingAlertWhenAlreadyWrittenToday() {
        let busNearby = Coordinate(latitude: 24.8095, longitude: 46.665)
        let due = ProximityAlertPolicy().busApproachingAlerts(
            busCoordinate: busNearby, busId: "bus_1", stops: stops,
            studentStops: ["student_01": "stop_10"], studentBus: ["student_01": "bus_1"],
            day: "2026-12-07", existingEventIds: ["busApproaching_student_01_stop_10_2026-12-07"])
        XCTAssertTrue(due.isEmpty)
    }

    // MARK: - كتابة التنبيه فعليًا (Firebase وهمي) — مرة وحدة حتى لو أكثر من جهاز لاحظ نفس الشي

    func testWriteApproachAlertsWritesOnceWithDeterministicKey() async throws {
        let client = FakeFirebaseClient()
        let writer = DerivedAlertWriter(publisher: FirebaseEventService(client: client, cursorStore: InMemoryCursorStore()))
        let busNearby = Coordinate(latitude: 24.8095, longitude: 46.665)
        for _ in 0..<2 {                                                          // جهازين لاحظوا نفس الشي
            try await writer.writeApproachAlerts(busCoordinate: busNearby, busId: "bus_1", stops: stops,
                                                 studentStops: ["student_01": "stop_10"], studentBus: ["student_01": "bus_1"],
                                                 existingEventIds: [], now: Date())
        }
        let today = DayFormatter.today
        let writes = client.sentRequests.filter { $0.path == "/events/busApproaching_student_01_stop_10_\(today).json" }
        XCTAssertEqual(writes.count, 1, "ينكتب مرة وحدة باليوم")
        XCTAssertEqual(writes.first?.body["type"] as? String, "busApproaching")
        XCTAssertEqual(writes.first?.body["studentId"] as? String, "student_01")
        XCTAssertEqual(writes.first?.body["busId"] as? String, "bus_1")
    }
}
