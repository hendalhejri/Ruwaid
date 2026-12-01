import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// مصدر الحقيقة الوحيد لمسار السائق — تشاركه كل شاشات السائق عن طريق @EnvironmentObject
// كل دورة: يحدد حافلة السائق اليوم من /data/buses، ثم يفحص غيابها وأحداثها ويطلّع التنبيهات
@MainActor
final class DriverSessionViewModel: ObservableObject {
    // حالة الشاشات
    enum LoadState {
        case loading                                   // نحمّل البيانات
        case active                                    // له حافلة فعّالة اليوم
        case unassigned(message: String)               // ما له حافلة (أو حافلته مع بديل) — رسالة توضيحية
        case failed(message: String)                   // فشل التحميل (يظهر في الرئيسية)
    }

    @Published private(set) var loadState: LoadState = .loading
    @Published private(set) var driver: DriverProfile?                 // السائق
    @Published private(set) var assignment: DriverAssignment = .unassigned   // تكليف اليوم
    @Published private(set) var bus: BusProfile?                       // الحافلة الحالية
    @Published private(set) var roster: [String: StudentProfile] = [:] // طلاب الحافلة الحالية فقط (مفتاح = studentId)
    @Published private(set) var parents: [String: ParentProfile] = [:] // أولياء أمورهم فقط (مفتاح = parentId)
    @Published private(set) var stopNames: [String: String] = [:]      // stopId → اسم الحي من /data/stops
    @Published private(set) var resolvedSchoolName: String?            // اسم المدرسة من /data/schools
    @Published var busAbsences: [IdentifiedAbsence] = []               // بلاغات غياب الحافلة الحالية (يحدّثها ملف +Alerts)
    @Published var busEvents: [IdentifiedTripEvent] = []               // "طفل منسي" و"قراءة غير متوقعة" للحافلة الحالية (يحدّثها +Alerts)
    @Published var passes: [IdentifiedCheckpointPass] = []             // مرور طلاب الحافلة اليوم (لمكانهم الحالي)
    @Published var activeUrgentAlert: DriverAlert?                     // يفتح شاشة التنبيه الحمراء
    @Published var verificationMessage: String?                        // لو ضغط "تحققت" والحساس للحين يقيس وزن
    @Published var isVerifying = false                                 // نعطّل الزر وقت التحقق
    @Published var isConfirmingEndTrip = false                         // تأكيد قبل إنهاء الرحلة
    @Published var isEndingTrip = false                                // نعطّل الزر وقت الفحص
    @Published var endTripMessage: String?                             // نتيجة الفحص (الحافلة فاضية / طفل منسي)

    let driverId: String                                               // مفتاح السائق في /data/drivers (من شاشة الدخول)

    let driverDirectory: DriverDirectory               // /data/drivers و /data/buses
    let assignmentResolver: BusAssignmentResolving     // قواعد الأساسي والبديل
    let studentDirectory: StudentDirectory             // /data/students
    let parentDirectory: ParentDirectory               // /data/parents
    let placesDirectory: PlacesDirectory               // /data/stops و /data/schools
    let absenceRegistry: AbsenceRegistry               // /absences
    let eventFeed: TripEventFeed                       // /events (نفس الخدمة حق ولي الأمر، بمؤشر خاص بهذا السائق)
    let notifier: NotificationSending                  // نفس خدمة التنبيهات حق ولي الأمر
    let checkpointLog: CheckpointLog                   // /checkpoints
    let busStates: BusStateRepository                  // /busState (وزن المقاعد الحي)
    let eventPublisher: TripEventPublishing            // "تحققت من الحافلة"
    let alertWriter: DerivedAlertWriting               // التصعيد لو حان وقته
    let tripEnder: TripEnding                          // "إنهاء الرحلة" (نفس منطق Wokwi والمحاكاة)
    let errorLogger: ErrorLogging                      // الأخطاء الدورية للـ console

    convenience init(driverId: String) {
        self.init(driverId: driverId,
                  driverDirectory: FirebaseDriverService(),
                  assignmentResolver: BusAssignmentResolver(),
                  studentDirectory: FirebaseStudentService(),
                  parentDirectory: FirebaseParentService(),
                  placesDirectory: FirebasePlacesService(),
                  absenceRegistry: FirebaseAbsenceService(cursorKey: "\(Config.Absences.driverCursorKey).\(driverId)"),   // مؤشر لكل سائق
                  eventFeed: FirebaseEventService(cursorKey: "\(Config.Events.driverCursorKey).\(driverId)"),            // عشان البديل والأساسي ما يتشاركون
                  notifier: LocalNotificationService(),
                  checkpointLog: FirebaseCheckpointService(),
                  busStates: FirebaseBusStateService(),
                  eventPublisher: FirebaseEventService(),
                  alertWriter: DerivedAlertWriter(publisher: FirebaseEventService()),
                  tripEnder: TripEndService(),
                  errorLogger: ConsoleErrorLogger())
    }

    init(driverId: String,
         driverDirectory: DriverDirectory,
         assignmentResolver: BusAssignmentResolving,
         studentDirectory: StudentDirectory,
         parentDirectory: ParentDirectory,
         placesDirectory: PlacesDirectory,
         absenceRegistry: AbsenceRegistry,
         eventFeed: TripEventFeed,
         notifier: NotificationSending,
         checkpointLog: CheckpointLog,
         busStates: BusStateRepository,
         eventPublisher: TripEventPublishing,
         alertWriter: DerivedAlertWriting,
         tripEnder: TripEnding,
         errorLogger: ErrorLogging) {
        self.driverId = driverId
        self.driverDirectory = driverDirectory
        self.assignmentResolver = assignmentResolver
        self.studentDirectory = studentDirectory
        self.parentDirectory = parentDirectory
        self.placesDirectory = placesDirectory
        self.absenceRegistry = absenceRegistry
        self.eventFeed = eventFeed
        self.notifier = notifier
        self.checkpointLog = checkpointLog
        self.busStates = busStates
        self.eventPublisher = eventPublisher
        self.alertWriter = alertWriter
        self.tripEnder = tripEnder
        self.errorLogger = errorLogger
    }

    // الحافلة الفعّالة الحين — كل الفلترة (طلاب، أولياء أمور، غياب، أحداث) تعتمد عليها، مو على الواجهة
    var busId: String? { assignment.activeBusId }

    // MARK: - التشغيل

    // يطلب الإذن (بعد الدخول)، ثم كل دورة: يحدّث التكليف ويفحص التنبيهات — لين تنلغي المهمة
    func start() async {
        await requestNotificationPermission()
        while !Task.isCancelled {
            await refresh()
            guard await waitForNextRefresh() else { return }
        }
    }

    // إعادة المحاولة من زر في الرئيسية لو فشل التحميل
    func retry() {
        Task { await refresh() }
    }


    private func requestNotificationPermission() async {
        do {
            if try await !notifier.requestAuthorization() {
                errorLogger.log(NotificationServiceError.permissionDenied, context: "إذن تنبيهات السائق")
            }
        } catch {
            errorLogger.log(error, context: "إذن تنبيهات السائق")
        }
    }

    private func waitForNextRefresh() async -> Bool {
        do {
            try await Task.sleep(for: Config.Polling.driverRefreshInterval)
            return true
        } catch {
            return false                               // انلغت المهمة
        }
    }

    // MARK: - الدورة

    // دورة وحدة: التكليف يتغير من إدارة المدرسة (أو المحاكاة) في أي لحظة، فنتحقق منه كل دورة
    // مو private عشان الاختبارات تشغّل دورة وحدة بدل الحلقة اللانهائية
    func refresh() async {
        do {
            try await syncAssignment()
        } catch {
            if isFirstLoad { loadState = .failed(message: error.localizedDescription) }   // أول تحميل فشل
            errorLogger.log(error, context: "تكليف السائق")
            return
        }
        guard busId != nil else { return }            // بدون حافلة فعّالة ما نفحص أي تنبيهات
        await refreshAbsences()
        await refreshPasses()
        await refreshBusEvents()
    }

    // يقرأ السائق والحافلات ويحدد التكليف؛ لو تغيّرت الحافلة يحمّل بياناتها من جديد
    private func syncAssignment() async throws {
        if driver == nil { driver = try await fetchDriver() }                       // السائق مرة وحدة
        let buses = try await driverDirectory.allBuses()
        let newAssignment = assignmentResolver.assignment(forDriver: driverId, buses: buses, today: DayFormatter.today)
        let busChanged = newAssignment.activeBusId != busId || isFirstLoad
        assignment = newAssignment
        bus = newAssignment.activeBusId.flatMap { buses[$0] }                       // بيانات الحافلة الحالية (تتحدث كل دورة)
        if busChanged { try await loadBusData() }
        loadState = unassignedMessage.map { .unassigned(message: $0) } ?? .active
    }

    private var isFirstLoad: Bool {
        switch loadState {
        case .loading, .failed: true
        case .active, .unassigned: false
        }
    }

    private func fetchDriver() async throws -> DriverProfile {
        guard let driver = try await driverDirectory.driver(withId: driverId) else {
            throw DriverSessionError.driverNotFound(code: driverId)
        }
        return driver
    }

    // MARK: - بيانات الحافلة الحالية

    // طلاب الحافلة وأولياء أمورهم وأسماء الأماكن — وكل شي من الحافلة السابقة ينمسح
    private func loadBusData() async throws {
        clearBusData()                                 // ما يبقى شي من حافلة ما عادت له
        guard let busId else { return }
        roster = try await studentDirectory.students(onBus: busId)   // الفلترة بالحافلة داخل الخدمة
        await loadParents()
        await loadPlaceNames()
    }

    private func clearBusData() {
        roster = [:]
        parents = [:]
        busAbsences = []
        busEvents = []
        passes = []
        resolvedSchoolName = nil
    }

    // أولياء أمور طلاب الحافلة فقط؛ فشل واحد ما يوقف الباقي (يظهر بدون رقم بس)
    private func loadParents() async {
        for parentId in Set(roster.values.map(\.parentId)) {
            do {
                if let parent = try await parentDirectory.parent(withId: parentId) { parents[parentId] = parent }
            } catch {
                errorLogger.log(error, context: "ولي الأمر \(parentId)")
            }
        }
    }

    // أسماء المحطات والمدرسة — إضافية، فشلها ما يمنع الشاشات
    private func loadPlaceNames() async {
        do {
            stopNames = try await placesDirectory.stopNames()
            if let schoolId = bus?.schoolId {
                resolvedSchoolName = try await placesDirectory.schoolName(withId: schoolId)
            }
        } catch {
            errorLogger.log(error, context: "أسماء المحطات والمدرسة")
        }
    }
}
