import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// مصدر الحقيقة لشاشات ولي الأمر: أطفاله الحقيقيين من /data وأحداثهم وغيابهم — تشاركه التبويبات عن طريق @EnvironmentObject
// يقرأ كل ٣ ثواني لأن status الطالب يتغير مع كل ركوب ونزول (من ESP32)
@MainActor
final class FamilyViewModel: ObservableObject {
    @Published private(set) var isLoading = true                       // أول تحميل
    @Published private(set) var parent: ParentProfile?                 // ولي الأمر الحالي
    @Published private(set) var children: [IdentifiedStudent] = []     // أطفاله بترتيب childIds
    @Published private(set) var events: [IdentifiedTripEvent] = []     // تنبيهات أطفاله اللي تخص ولي الأمر (من الأقدم للأحدث)
    @Published private(set) var passes: [IdentifiedCheckpointPass] = [] // مرور أطفاله عند نقاط التفتيش
    @Published private(set) var absences: [IdentifiedAbsence] = []     // بلاغات غياب أطفاله
    @Published private(set) var schoolNames: [String: String] = [:]    // schoolId → اسم المدرسة
    @Published private(set) var stopNames: [String: String] = [:]      // stopId → اسم الحي
    @Published private(set) var stops: [String: Stop] = [:]            // stopId → المحطة (لتنبيه اقتراب الحافلة)
    @Published private(set) var buses: [String: BusProfile] = [:]      // busId → الحافلة (للوحة وقائد المركبة)
    @Published private(set) var leader: DriverProfile?                 // قائد مركبة الطفل الأول اليوم (أساسي أو بديل)

    let parentId: String                               // ولي الأمر الحالي

    private let family: FamilyDirectory                // أطفال ولي الأمر
    private let parentDirectory: ParentDirectory       // اسم ولي الأمر وجواله
    private let placesDirectory: PlacesDirectory       // أسماء المدارس والمحطات
    private let driverDirectory: DriverDirectory       // الحافلات والسائقين
    private let assignmentResolver: BusAssignmentResolving   // مين يسوق الحافلة اليوم
    private let eventFeed: TripEventFeed               // /events (للعرض فقط، ما يحرّك مؤشر التنبيهات)
    private let absenceRegistry: AbsenceRegistry       // /absences
    private let checkpointLog: CheckpointLog           // /checkpoints
    private let tripService: TripRemoteService         // موقع الباص الحالي (لتنبيه اقتراب الحافلة بس)
    private let alertWriter: DerivedAlertWriting       // يكتب "نزل وما دخل" والتصعيد واقتراب الحافلة لو حان وقتها
    private let errorLogger: ErrorLogging              // الأخطاء للـ console فقط

    convenience init() {
        self.init(parentId: MockData.currentParentId,
                  family: FamilyService(),
                  parentDirectory: FirebaseParentService(),
                  placesDirectory: FirebasePlacesService(),
                  driverDirectory: FirebaseDriverService(),
                  assignmentResolver: BusAssignmentResolver(),
                  eventFeed: FirebaseEventService(),
                  absenceRegistry: FirebaseAbsenceService(),
                  checkpointLog: FirebaseCheckpointService(),
                  tripService: FirebaseTripService(),
                  alertWriter: DerivedAlertWriter(publisher: FirebaseEventService()),
                  errorLogger: ConsoleErrorLogger())
    }

    init(parentId: String,
         family: FamilyDirectory,
         parentDirectory: ParentDirectory,
         placesDirectory: PlacesDirectory,
         driverDirectory: DriverDirectory,
         assignmentResolver: BusAssignmentResolving,
         eventFeed: TripEventFeed,
         absenceRegistry: AbsenceRegistry,
         checkpointLog: CheckpointLog,
         tripService: TripRemoteService,
         alertWriter: DerivedAlertWriting,
         errorLogger: ErrorLogging) {
        self.parentId = parentId
        self.family = family
        self.parentDirectory = parentDirectory
        self.placesDirectory = placesDirectory
        self.driverDirectory = driverDirectory
        self.assignmentResolver = assignmentResolver
        self.eventFeed = eventFeed
        self.absenceRegistry = absenceRegistry
        self.checkpointLog = checkpointLog
        self.tripService = tripService
        self.alertWriter = alertWriter
        self.errorLogger = errorLogger
    }

    // MARK: - التشغيل

    // يحمّل الثابت مرة، ثم يحدّث الأطفال وأحداثهم كل فترة لين تنلغي المهمة
    func start() async {
        await loadReferenceData()
        while !Task.isCancelled {
            await refresh()
            isLoading = false
            guard await waitForNextRefresh() else { return }
        }
    }

    // دورة وحدة: الأطفال (status) + أحداثهم + غيابهم (مو private عشان الاختبارات)
    func refresh() async {
        await refreshChildren()
        await refreshPasses()
        await refreshEvents()
        await refreshAbsences()
        await writeApproachAlertsIfPossible()
    }

    private func waitForNextRefresh() async -> Bool {
        do {
            try await Task.sleep(for: Config.Polling.tripRefreshInterval)
            return true
        } catch {
            return false                               // انلغت المهمة
        }
    }

    // MARK: - البيانات الثابتة (ولي الأمر، الأماكن، الحافلات، القائد)

    func loadReferenceData() async {
        await perform("بيانات ولي الأمر") { self.parent = try await self.parentDirectory.parent(withId: self.parentId) }
        await perform("أسماء المحطات") {
            self.stops = try await self.placesDirectory.stops()
            self.stopNames = self.stops.mapValues(\.displayName)   // اسم الحي حسب اللغة
        }
        await perform("الحافلات") { self.buses = try await self.driverDirectory.allBuses() }
    }

    // MARK: - التحديث الدوري

    private func refreshChildren() async {
        await perform("أطفال ولي الأمر") {
            self.children = try await self.family.children(ofParent: self.parentId)
            try await self.loadSchoolNames()
            try await self.loadLeader()
        }
    }

    // أسماء مدارس الأطفال (مرة لكل مدرسة)
    private func loadSchoolNames() async throws {
        for schoolId in Set(children.compactMap(\.profile.schoolId)) where schoolNames[schoolId] == nil {
            schoolNames[schoolId] = try await placesDirectory.schoolName(withId: schoolId)
        }
    }

    // قائد مركبة الطفل الأول اليوم (لو فيه بديل فعّال يطلع البديل)
    private func loadLeader() async throws {
        guard let bus = children.first.flatMap({ buses[$0.profile.busId] }),
              let driverId = assignmentResolver.activeDriverId(of: bus, today: DayFormatter.today),
              driverId != leaderId else { return }     // نفس القائد = ما نطلبه مرة ثانية
        leader = try await driverDirectory.driver(withId: driverId)
        leaderId = driverId
    }
    private var leaderId: String?                      // آخر قائد حمّلناه

    private func refreshPasses() async {
        await perform("مرور الأطفال") {
            let childIds = Set(self.children.map(\.id))
            self.passes = try await self.checkpointLog.fetchRecentPasses().filter { childIds.contains($0.record.studentId) }   // أطفالي فقط
        }
    }

    // تنبيهات أطفالي اللي تخص ولي الأمر — وأكتب اللي حان وقته (ما عندنا خادم يحسب المهل)
    private func refreshEvents() async {
        await perform("أحداث الأطفال") {
            let childIds = Set(self.children.map(\.id))
            let childEvents = try await self.eventFeed.fetchRecentEvents().filter { childIds.contains($0.record.studentId) }
            try await self.alertWriter.writeDueAlerts(passes: self.passes, events: childEvents, studentIds: childIds,
                                                      studentBus: self.childBuses, now: Date())
            self.events = childEvents.filter { CheckpointAlertPolicy.audience(for: $0.record).contains(.parent) }   // اللي يخص ولي الأمر بس
        }
    }

    private var childBuses: [String: String] {
        Dictionary(uniqueKeysWithValues: children.map { ($0.id, $0.profile.busId) })
    }

    private var childStops: [String: String] {
        Dictionary(uniqueKeysWithValues: children.map { ($0.id, $0.profile.stopId) })
    }

    // تنبيه "الحافلة قريبة": نقرأ موقع الباص الحالي ونقارنه بمحطات أطفالي — بدون خادم يحسبها
    private func writeApproachAlertsIfPossible() async {
        await perform("اقتراب الحافلة") {
            guard let busId = self.children.first?.profile.busId else { return }
            let trip = try await self.tripService.fetchTrip()
            guard let lat = trip.lat, let lng = trip.lng else { return }
            let route = ReplayRoute(routeId: trip.routeId)                     // المسار الشغّال (GeoLife لو ما فيه)
            try await self.alertWriter.writeApproachAlerts(
                busCoordinate: Coordinate(latitude: lat, longitude: lng), busId: busId,
                stops: route.applyingStopOverrides(to: self.stops),              // الرياض: محطة دانة على مساره
                studentStops: self.childStops, studentBus: self.childBuses,
                existingEventIds: Set(self.events.map(\.id)),
                eventKeySuffix: route.approachEventKeySuffix, now: Date())      // GeoLife بدون ذيل
        }
    }

    private func refreshAbsences() async {
        await perform("غياب الأطفال") {
            self.absences = try await self.absenceRegistry.fetchAbsences(forStudents: Set(self.children.map(\.id)))
        }
    }

    // MARK: - بلاغ الغياب (انتقل من LiveTripViewModel)

    // يرسل البلاغ للطفل المختار (السائق ولوحة المدرسة يقرونه من /absences)
    func reportAbsence(childId: String, tripName: String, reason: String, date: String) async {
        guard let child = children.first(where: { $0.id == childId }) else { return }
        let report = AbsenceReport(studentId: child.id, busId: child.profile.busId, date: date, tripName: tripName, reason: reason)
        await perform("إرسال بلاغ الغياب") {
            try await self.absenceRegistry.submit(report)
            await self.refreshAbsences()               // الحالة تتغير لـ "غائب" فورًا
        }
    }

    // MARK: - الأخطاء

    // عملية وحدة: فشلها يتسجّل في الـ console وما يوقف الباقي (الشاشات ما تتغير)
    private func perform(_ context: String, _ operation: () async throws -> Void) async {
        do {
            try await operation()
        } catch {
            errorLogger.log(error, context: context)
        }
    }
}
