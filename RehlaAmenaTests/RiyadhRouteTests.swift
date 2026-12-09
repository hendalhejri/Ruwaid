import XCTest                                         // إطار الاختبارات
@testable import RehlaAmena

// اختيار مسار الإعادة: GeoLife (بكين) افتراضيًا، أو المسار المسجّل في الرياض
// نتأكد إن الاختيار يوصل لـ /trip، وإن ETA وتنبيه ٥٠٠ م يتبعونه، وإن إحصائيات GeoLife ما تتغيّر
@MainActor
final class RiyadhRouteTests: XCTestCase {

    // مسار بكين وهمي (٣ نقاط) ومسار رياض وهمي (٣ نقاط) — بعيدين عن بعض عمدًا
    private static let beijing = [TripPoint(time: Date(timeIntervalSince1970: 0), lat: 39.990, lng: 116.300),
                                  TripPoint(time: Date(timeIntervalSince1970: 1), lat: 39.995, lng: 116.300),
                                  TripPoint(time: Date(timeIntervalSince1970: 2), lat: 40.000, lng: 116.300)]
    private static let riyadh = [TripPoint(time: Date(timeIntervalSince1970: 0), lat: 24.780, lng: 46.700),
                                 TripPoint(time: Date(timeIntervalSince1970: 1), lat: 24.785, lng: 46.700),
                                 TripPoint(time: Date(timeIntervalSince1970: 2), lat: 24.790, lng: 46.700)]

    // كل مسار يرجع نقاطه الوهمية
    private static func loader(_ route: ReplayRoute) -> TripFileLoading {
        FakeTripFileLoader(points: route == .riyadhCar ? riyadh : beijing)
    }

    // MARK: - المسار من /trip/routeId

    func testRouteIdFallsBackToGeolife() {
        XCTAssertEqual(ReplayRoute(routeId: nil), .geolifeBeijing, "باص حي أو بيانات قديمة بدون routeId = GeoLife")
        XCTAssertEqual(ReplayRoute(routeId: "riyadh"), .riyadhCar)
        XCTAssertEqual(ReplayRoute(routeId: "unknown"), .geolifeBeijing, "قيمة غريبة ما تكسر الحساب")
        XCTAssertEqual(ReplayRoute.defaultSelection, .riyadhCar, "الشاشة تبدأ بالرياض، أما الرجوع بدون routeId يبقى GeoLife")
    }

    // MARK: - شاشة الإعادة

    private func makeReplay(client: FakeFirebaseClient) -> TripReplayViewModel {
        TripReplayViewModel(fileLoader: Self.loader, tripService: FirebaseTripService(client: client),
                            distanceService: GeoDistanceService())
    }

    func testReplayDefaultsToRiyadhAndSwitchingLoadsGeolife() {
        let viewModel = makeReplay(client: FakeFirebaseClient())
        viewModel.loadTrip()
        XCTAssertEqual(viewModel.selectedRoute, .riyadhCar, "الرياض هو الاختيار الافتراضي في الشاشة")
        XCTAssertEqual(viewModel.points.map(\.lat), Self.riyadh.map(\.lat))
        XCTAssertEqual(viewModel.routeOptions.map(\.title), ["رحلة باص حقيقية — GeoLife (بكين)", "مسار مسجّل في الرياض (سيارة)"])
        XCTAssertEqual(viewModel.creditText, "تسجيل GPS حقيقي بسيارة في الرياض")

        viewModel.selectedRoute = .geolifeBeijing                                // المستخدم اختار GeoLife
        XCTAssertEqual(viewModel.points.map(\.lat), Self.beijing.map(\.lat), "يقرأ ملف GeoLife فورًا")
        XCTAssertEqual(viewModel.currentIndex, 0, "يرجع لأول نقطة")
        XCTAssertEqual(viewModel.creditText, "بيانات Geolife — Microsoft Research")
    }

    func testReplaySendsSelectedRouteToTrip() async throws {
        let client = FakeFirebaseClient()
        let viewModel = makeReplay(client: client)
        viewModel.loadTrip()                                                     // مثل onAppear في الشاشة (الرياض افتراضيًا)
        XCTAssertEqual(viewModel.selectedRoute, .riyadhCar)
        viewModel.speedMultiplier = 20                                           // أسرع شي عشان يخلص الاختبار بسرعة
        viewModel.start()
        for _ in 0..<100 where viewModel.isRunning { try await Task.sleep(for: .milliseconds(20)) }   // ننتظر نهاية الإعادة
        let writes = client.sentRequests.filter { $0.path == Config.Firebase.tripPath }
        XCTAssertFalse(writes.isEmpty)
        XCTAssertTrue(writes.allSatisfy { $0.body["routeId"] as? String == "riyadh" }, "جوال ولي الأمر يعرف المسار")
        XCTAssertTrue(writes.allSatisfy { $0.body["source"] as? String == "riyadh-replay" })
    }

    func testLiveBusGpsClearsRouteId() async throws {
        let client = FakeFirebaseClient()
        try await FirebaseTripService(client: client).updateTripLocation(
            TripLocationUpdate(latitude: 24.7, longitude: 46.6, speedKmh: 30, updatedAt: Date(), source: "bus-gps", elapsedTripMinutes: 1))
        XCTAssertTrue(client.sentRequests.first?.body["routeId"] is NSNull, "الباص الحي يمسح مسار إعادة قديم (null في PATCH)")
    }

    // MARK: - ETA عند ولي الأمر

    func testParentEtaFollowsSelectedRouteWithGeolifeSpeed() {
        let viewModel = LiveTripViewModel(tripService: FirebaseTripService(client: FakeFirebaseClient()),
                                          errorLogger: RecordingLogger(), routeLoader: Self.loader)
        viewModel.trip = LiveTrip(lat: Self.riyadh[1].lat, lng: Self.riyadh[1].lng, routeId: "riyadh")   // الباص في نص مسار الرياض
        let remaining = GeoDistanceService().distanceInMeters(from: Self.riyadh[1], to: Self.riyadh[2])
        XCTAssertEqual(viewModel.currentRoute, .riyadhCar)
        XCTAssertEqual(viewModel.remainingDistanceMeters ?? -1, remaining, accuracy: 1, "المسافة على مسار الرياض")
        XCTAssertEqual(viewModel.etaMinutes, max(1, Int(((remaining / 1000 / Config.Geolife.averageSpeedKmh) * 60).rounded())),
                       "السرعة تبقى متوسط GeoLife (٣٤ رحلة) مو سرعة السيارة")

        viewModel.trip = LiveTrip(lat: Self.beijing[1].lat, lng: Self.beijing[1].lng)   // بدون routeId
        XCTAssertEqual(viewModel.currentRoute, .geolifeBeijing)
        XCTAssertEqual(viewModel.remainingDistanceMeters ?? -1,
                       GeoDistanceService().distanceInMeters(from: Self.beijing[1], to: Self.beijing[2]), accuracy: 1, "GeoLife زي قبل")
    }

    // MARK: - محطة دانة على مسار الرياض

    // الثابت في Config لازم يطابق نقطة الـ ٧٠٪ من الملف الحقيقي داخل التطبيق
    func testRiyadhStopConstantIsAt70PercentOfBundledRoute() throws {
        let points = try TripFileLoader(fileName: Config.TripReplay.Riyadh.fileName).loadTripPoints()
        XCTAssertEqual(points.count, 495, "riyadh_trip.csv داخل التطبيق")
        let distance = GeoDistanceService()
        let segments = zip(points, points.dropFirst()).map { distance.distanceInMeters(from: $0, to: $1) }
        let target = segments.reduce(0, +) * Config.TripReplay.Riyadh.parentStopRouteFraction
        var covered = 0.0
        var index = 0
        while covered + segments[index] < target { covered += segments[index]; index += 1 }   // القطعة اللي فيها الـ ٧٠٪
        let stop = TripPoint(time: Date(), lat: Config.TripReplay.Riyadh.parentStopLat, lng: Config.TripReplay.Riyadh.parentStopLng)
        XCTAssertLessThan(distance.distanceInMeters(from: points[index], to: stop), 30, "المحطة عند ~٧٠٪ من طول المسار")
    }

    func testStopOverrideAppliesOnlyOnRiyadhRoute() {
        let stops = ["stop_01": Stop(name: "حي الياسمين", lat: 40.0015, lng: 116.3956),   // إحداثية GeoLife في Firebase
                     "stop_10": Stop(name: "حي الندى", lat: 39.9952, lng: 116.3283)]
        let riyadhStops = ReplayRoute.riyadhCar.applyingStopOverrides(to: stops)
        XCTAssertEqual(riyadhStops["stop_01"]?.lat, Config.TripReplay.Riyadh.parentStopLat)
        XCTAssertEqual(riyadhStops["stop_01"]?.name, "حي الياسمين", "الاسم ما يتغيّر")
        XCTAssertEqual(riyadhStops["stop_10"]?.lat, 39.9952, "باقي المحطات زي ما هي")
        XCTAssertEqual(ReplayRoute.geolifeBeijing.applyingStopOverrides(to: stops)["stop_01"]?.lat, 40.0015, "GeoLife ما يتغيّر")
    }

    // مسار كامل: ولي الأمر يقرأ /trip (الرياض، الباص جنب محطة دانة) ← يكتب تنبيه الاقتراب بمفتاح الرياض
    func testParentWritesApproachAlertForDanaOnRiyadhRoute() async {
        let client = FakeFirebaseClient()
        // نفس بيانات FamilyViewModelTests (ولي الأمر والحافلة والقائد والمدرسة)
        client.responses["/data/parents/parent_01.json"] = #"{"name": "ناصر العبدالله", "phone": "0500000001", "childIds": ["student_01", "student_02"]}"#
        client.responses["/data/students.json"] = Fixture.studentsJSON
        client.responses["/data/buses.json"] = Fixture.collection(["bus_1": Fixture.busJSON(primary: "driver_1")])
        client.responses["/data/drivers/driver_1.json"] = #"{"code": "1001", "name": "سالم العتيبي", "phone": "0500000901"}"#
        client.responses["/data/schools/school_1.json"] = #"{"name": "الابتدائية الأولى"}"#
        client.responses["/data/stops.json"] = #"{"stop_10": {"name": "حي الندى", "lat": 39.995226, "lng": 116.328271}, "stop_01": {"name": "حي الياسمين", "lat": 40.001543, "lng": 116.395586}}"#
        let busLat = Config.TripReplay.Riyadh.parentStopLat + 0.002                // ~٢٢٠ م قبل المحطة
        client.responses[Config.Firebase.tripPath] = #"{"lat": \#(busLat), "lng": \#(Config.TripReplay.Riyadh.parentStopLng), "routeId": "riyadh"}"#
        let viewModel = FamilyViewModel(parentId: "parent_01",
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
        await viewModel.loadReferenceData()
        await viewModel.refresh()
        let approaching = client.sentRequests.filter { $0.path.hasPrefix("/events/busApproaching_") }.map(\.path)
        XCTAssertEqual(approaching, ["/events/busApproaching_student_02_stop_01_\(DayFormatter.today)_riyadh.json"],
                       "دانة بس (محطتها على مسار الرياض)، وسلمان محطته في بكين فما يطلع له")
    }

    // MARK: - الإعادة في الخلفية (أدوات العرض)

    func testSharedReplayIsOneInstanceForTheWholeApp() {
        XCTAssertTrue(TripReplayViewModel.shared === TripReplayViewModel.shared, "نسخة وحدة: الشاشة ترجع لنفس الرحلة الشغالة")
    }

    // الرجوع للشاشة (onAppear) ما يرجّع التقدم لأول نقطة
    func testReturningToReplayScreenKeepsProgress() async throws {
        let viewModel = makeReplay(client: FakeFirebaseClient())
        viewModel.loadTripIfNeeded()                                            // أول فتح للشاشة
        XCTAssertEqual(viewModel.points.count, Self.riyadh.count)
        viewModel.speedMultiplier = 20
        viewModel.start()
        for _ in 0..<100 where viewModel.isRunning { try await Task.sleep(for: .milliseconds(20)) }   // ننتظر نهاية الإعادة
        let reached = viewModel.currentIndex
        XCTAssertGreaterThan(reached, 0)
        viewModel.loadTripIfNeeded()                                            // رجعنا للشاشة
        XCTAssertEqual(viewModel.currentIndex, reached, "يعرض التقدم الحالي، ما يرجع للبداية")
    }
}
