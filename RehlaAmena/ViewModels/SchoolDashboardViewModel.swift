import Foundation                                      // Task و Date
import Combine                                         // ObservableObject و @Published

// لوحة المدرسة: كل الطلاب ومكانهم الحالي، والتنبيهات اللي تخص المدرسة، واللي نزلوا وما دخلوا
// المدرسة دورها يسمح لها تشوف كل الحافلات — وهي أنسب جهاز يكتب التنبيهات المستحقة لأنه يشوف الكل
@MainActor
final class SchoolDashboardViewModel: ObservableObject {
    @Published private(set) var students: [String: StudentProfile] = [:]   // كل الطلاب
    @Published private(set) var passes: [IdentifiedCheckpointPass] = []    // مرور اليوم
    @Published private(set) var events: [IdentifiedTripEvent] = []         // تنبيهات تخص المدرسة
    @Published private(set) var absentTodayIds: Set<String> = []           // غائبين اليوم
    @Published private(set) var buses: [String: BusProfile] = [:]          // الحافلات
    @Published private(set) var driverNames: [String: String] = [:]        // driverId → الاسم
    @Published private(set) var parents: [String: ParentProfile] = [:]     // parentId → بياناته (الاسم والجوال) — للتواصل عند الغياب أو الطوارئ

    private let studentDirectory: StudentDirectory     // /data/students
    private let driverDirectory: DriverDirectory       // /data/buses و /data/drivers
    private let checkpointLog: CheckpointLog           // /checkpoints
    private let eventFeed: TripEventFeed               // /events (للعرض)
    private let absenceRegistry: AbsenceRegistry       // /absences
    private let alertWriter: DerivedAlertWriting       // يكتب المهل والتصعيد
    private let assignmentResolver: BusAssignmentResolving   // قائد كل حافلة اليوم
    private let parentDirectory: ParentDirectory       // /data/parents — بيانات أولياء الأمور لشاشات المدرسة
    private let resolver = StudentLocationResolver()   // المكان من المرور
    private let errorLogger: ErrorLogging

    convenience init() {
        self.init(studentDirectory: FirebaseStudentService(), driverDirectory: FirebaseDriverService(),
                  checkpointLog: FirebaseCheckpointService(), eventFeed: FirebaseEventService(),
                  absenceRegistry: FirebaseAbsenceService(), alertWriter: DerivedAlertWriter(publisher: FirebaseEventService()),
                  assignmentResolver: BusAssignmentResolver(), parentDirectory: FirebaseParentService(), errorLogger: ConsoleErrorLogger())
    }

    init(studentDirectory: StudentDirectory, driverDirectory: DriverDirectory, checkpointLog: CheckpointLog,
         eventFeed: TripEventFeed, absenceRegistry: AbsenceRegistry, alertWriter: DerivedAlertWriting,
         assignmentResolver: BusAssignmentResolving, parentDirectory: ParentDirectory, errorLogger: ErrorLogging) {
        self.studentDirectory = studentDirectory
        self.driverDirectory = driverDirectory
        self.checkpointLog = checkpointLog
        self.eventFeed = eventFeed
        self.absenceRegistry = absenceRegistry
        self.alertWriter = alertWriter
        self.assignmentResolver = assignmentResolver
        self.parentDirectory = parentDirectory
        self.errorLogger = errorLogger
    }

    // MARK: - التشغيل

    func start() async {
        while !Task.isCancelled {
            await refresh()
            guard await waitForNextRefresh() else { return }
        }
    }

    // دورة وحدة (مو private عشان الاختبارات)
    func refresh() async {
        do {
            students = try await studentDirectory.allStudents()
            buses = try await driverDirectory.allBuses()
            driverNames = Dictionary(uniqueKeysWithValues: try await driverDirectory.allDrivers().map { ($0.id, $0.profile.displayName ?? $0.id) })
            passes = try await checkpointLog.fetchRecentPasses()
            absentTodayIds = Set(try await absenceRegistry.fetchAbsences(forStudents: Set(students.keys))
                .filter { $0.record.date == DayFormatter.today }.map(\.record.studentId))
            let recent = try await eventFeed.fetchRecentEvents()
            try await alertWriter.writeDueAlerts(passes: passes, events: recent, studentIds: Set(students.keys),
                                                 studentBus: students.mapValues(\.busId), now: Date())
            events = recent.filter { CheckpointAlertPolicy.audience(for: $0.record).contains(.school) }   // اللي يخص المدرسة
            await loadParents()   // أولياء أمور كل الطلاب — عشان صف الطالب يعرض اسم وجوال ولي أمره
        } catch {
            errorLogger.log(error, context: "لوحة المدرسة")
        }
    }

    // أولياء أمور كل الطلاب الحاليين؛ فشل واحد ما يوقف الباقي (الصف يعرض بدون رقم بس)
    private func loadParents() async {
        for parentId in Set(students.values.map(\.parentId)) where parents[parentId] == nil {
            do {
                if let parent = try await parentDirectory.parent(withId: parentId) { parents[parentId] = parent }
            } catch {
                errorLogger.log(error, context: "ولي الأمر \(parentId)")
            }
        }
    }

    private func waitForNextRefresh() async -> Bool {
        do {
            try await Task.sleep(for: Config.Polling.tripRefreshInterval)
            return true
        } catch {
            return false
        }
    }

    // MARK: - الطلاب

    func location(of id: String) -> LocationTimeline {
        resolver.timeline(of: id, passes: passes, day: DayFormatter.today)
    }

    // كل الطلاب مع مكانهم الحالي، مرتبين بالاسم
    var studentRows: [Student] {
        students.map { id, profile in makeRow(id: id, profile: profile) }.sorted { $0.name < $1.name }
    }

    func studentRows(onBus busId: String) -> [Student] {
        students.filter { $0.value.busId == busId }.map { makeRow(id: $0.key, profile: $0.value) }.sorted { $0.name < $1.name }
    }

    // نزلوا من الباص وما دخلوا المدرسة للحين (قبل ما تخلص المهلة)
    var offBusStudents: [Student] {
        studentRows.filter { location(of: $0.id).location == .offBus }
    }

    private func makeRow(id: String, profile: StudentProfile) -> Student {
        let timeline = location(of: id)
        let status = absentTodayIds.contains(id)
            ? (title: GenderedWords(isFemale: profile.isFemale).absentToday, kind: EventKind.info)
            : timeline.location.status(isFemale: profile.isFemale, arrivedHomeToday: !timeline.transitions.isEmpty)
        let parent = parents[profile.parentId]   // بيانات ولي الأمر لو وصلت (قد تكون لسه ما تحمّلت)
        return Student(id: id, name: profile.displayName,   // الاسم/اللوحة حسب اللغة
                       grade: FamilyViewModel.gradeOrdinal(profile.grade),   // الرتبة مباشرة: نفس الناتج العربي ويشتغل بالإنجليزي
                       bus: busLabel(profile.busId), statusTitle: status.title, statusKind: status.kind,
                       parentName: parent?.displayName, parentPhone: parent?.phone)
    }

    // MARK: - التنبيهات

    // اليوم فقط، الأحدث أول: التصعيد، نزل وما دخل، طلع وما ركب، القراءات غير المتوقعة، والوصول المتأخر ✅
    // تنبيه المهلة اللي انحل (الطالب وصل بعده) ما يظهر — مكانه تنبيه الوصول المتأخر
    var alerts: [AttentionAlert] {
        let resolved = CheckpointAlertPolicy.resolvedEventIds(in: events)
        return events.filter { DayFormatter.string(from: Date(millisecondsSince1970: $0.record.timestamp)) == DayFormatter.today }
            .filter { !resolved.contains($0.id) }
            .reversed()
            .map { UrgentAlertFactory.schoolAlert(for: $0.record.type, student: students[$0.record.studentId],
                                                  busLabel: busLabel($0.record.busId ?? students[$0.record.studentId]?.busId ?? ""),
                                                  lateMinutes: $0.record.lateMinutes) }
    }

    // MARK: - الحافلات

    // بطاقة كل حافلة من البيانات الحقيقية (نفس BusCard)
    var busCards: [Bus] {
        buses.sorted { $0.key < $1.key }.map { busId, profile in
            let rows = students.filter { $0.value.busId == busId }
            let onBoard = rows.keys.filter { location(of: $0).location.isOnBus }.count
            let atSchool = rows.keys.filter { location(of: $0).location == .atSchool }.count
            let total = profile.studentCount ?? rows.count
            let driverId = assignmentResolver.activeDriverId(of: profile, today: DayFormatter.today)
            return Bus(number: profile.displayPlate ?? busId,   // الاسم/اللوحة حسب اللغة
                       leader: driverId.flatMap { driverNames[$0] } ?? "—",
                       area: rows.first.map { _ in L10n.tr("\(rows.count) طالب") } ?? "",   // مترجم حسب لغة التطبيق
                       onBoard: onBoard,
                       total: total,
                       progress: total > 0 ? Double(atSchool) / Double(total) : 0,     // نسبة اللي دخلوا المدرسة
                       eta: "—",
                       needsAttention: events.contains { $0.record.busId == busId && isToday($0.record.timestamp) },
                       busId: busId)
        }
    }

    var busCount: Int { buses.count }
    var studentsOnBoardCount: Int { students.keys.filter { location(of: $0).location.isOnBus }.count }
    var totalStudentsCount: Int { students.count }
    var absentTodayCount: Int { absentTodayIds.count }   // عدد الغائبين اليوم (لخانة ملخص اليوم عند المدرسة)

    private func busLabel(_ busId: String) -> String { buses[busId]?.displayPlate ?? busId }
    private func isToday(_ milliseconds: Double) -> Bool {
        DayFormatter.string(from: Date(millisecondsSince1970: milliseconds)) == DayFormatter.today
    }
}
