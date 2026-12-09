#if DEBUG   // أداة عرض فقط — ما تنبني في نسخة المتجر (Release)
import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// مين فتح شاشة المحاكاة — يحدد خيارات الطفل
enum SimulatorAudience {
    case parent                                        // من إعدادات ولي الأمر
    case driver(busId: String?)                        // من إعدادات السائق (حافلته الحالية، nil = ما له حافلة)
}

// طفل يقدر نرسل له حدث
struct SimulatorTarget: Identifiable {
    let id: String                                     // studentId
    let profile: StudentProfile                        // بياناته (للحافلة والمحطة)
    let title: String                                  // النص المعروض في الاختيار
    let hint: String                                   // وش المفروض يصير
}

// شاشة "محاكاة الأحداث" المؤقتة: تمثّل قارئات نقاط التفتيش وحساس المقاعد وإدارة المدرسة — نفس سيناريوهات Wokwi
@MainActor
final class EventSimulatorViewModel: ObservableObject {
    @Published private(set) var targets: [SimulatorTarget] = []    // خياران: داخل الصلاحية وخارجها (اختبار)
    @Published var selectedTargetId: String?                       // الطفل المختار
    @Published private(set) var isSending = false                  // نعطّل الأزرار وقت الإرسال
    @Published private(set) var statusMessage: String?             // آخر عملية نجحت
    @Published private(set) var errorMessage: String?              // آخر خطأ (يظهر بالأحمر)
    @Published private(set) var seatsOccupied = false              // حساس المقاعد يقيس وزن؟
    @Published var isConfirmingNewDay = false                      // رسالة التأكيد قبل المسح

    let audience: SimulatorAudience                    // ولي أمر أو سائق
    let checkpointButtons: [(title: String, checkpoint: CheckpointKind, direction: PassDirection)] = [
        (L10n.tr("🚌 ركب (باب الباص · داخل)"), .busDoor, .in),   // مترجم حسب لغة التطبيق
        (L10n.tr("🚌 نزل (باب الباص · طالع)"), .busDoor, .out),   // مترجم حسب لغة التطبيق
        (L10n.tr("🏫 دخل (بوابة المدرسة · داخل)"), .schoolGate, .in),   // مترجم حسب لغة التطبيق
        (L10n.tr("🏫 طلع (بوابة المدرسة · طالع)"), .schoolGate, .out)   // مترجم حسب لغة التطبيق
    ]

    private let eventPublisher: TripEventPublishing    // يكتب في /events
    private let absenceRegistry: AbsenceRegistry       // يكتب في /absences
    private let studentDirectory: StudentDirectory     // طلاب الحافلات
    private let driverDirectory: DriverDirectory       // الحافلات (عشان نلقى "حافلة ثانية")
    private let family: FamilyDirectory                // أطفال ولي الأمر الحالي
    private let recorder: CheckpointRecording          // يسجّل المرور ويتحقق من الحالة
    private let checkpointLog: CheckpointLog           // المرورات (للطفل المنسي)
    private let busStates: BusStateRepository          // وزن المقاعد
    private let eventFeed: TripEventFeed               // الأحداث (لتجاوز المهلة)
    private let dayReset: DemoDayResetting             // "بدء يوم جديد"
    private let tripEnder: TripEnding                  // "إنهاء الرحلة" (نفس منطق السائق)

    convenience init(audience: SimulatorAudience) {
        self.init(audience: audience,
                  eventPublisher: FirebaseEventService(),
                  absenceRegistry: FirebaseAbsenceService(),
                  studentDirectory: FirebaseStudentService(),
                  driverDirectory: FirebaseDriverService(),
                  family: FamilyService(),
                  recorder: CheckpointRecorder(),
                  checkpointLog: FirebaseCheckpointService(),
                  busStates: FirebaseBusStateService(),
                  eventFeed: FirebaseEventService(),
                  dayReset: DemoDayResetService(),
                  tripEnder: TripEndService())
    }

    init(audience: SimulatorAudience,
         eventPublisher: TripEventPublishing,
         absenceRegistry: AbsenceRegistry,
         studentDirectory: StudentDirectory,
         driverDirectory: DriverDirectory,
         family: FamilyDirectory,
         recorder: CheckpointRecording,
         checkpointLog: CheckpointLog,
         busStates: BusStateRepository,
         eventFeed: TripEventFeed,
         dayReset: DemoDayResetting,
         tripEnder: TripEnding) {
        self.audience = audience
        self.eventPublisher = eventPublisher
        self.absenceRegistry = absenceRegistry
        self.studentDirectory = studentDirectory
        self.driverDirectory = driverDirectory
        self.family = family
        self.recorder = recorder
        self.checkpointLog = checkpointLog
        self.busStates = busStates
        self.eventFeed = eventFeed
        self.dayReset = dayReset
        self.tripEnder = tripEnder
    }

    // MARK: - نصوص الشاشة

    var selectedTarget: SimulatorTarget? { targets.first { $0.id == selectedTargetId } }
    var canReportAbsence: Bool { if case .driver = audience { true } else { false } }   // زر الغياب للسائق فقط
    var canSend: Bool { selectedTarget != nil && !isSending }

    // ملاحظة لو السائق ما له حافلة اليوم
    var missingBusNote: String? {
        if case .driver(nil) = audience { return L10n.tr("ما لك حافلة فعّالة اليوم — اختيار «في حافلتك» غير متاح") }   // مترجم حسب لغة التطبيق
        return nil
    }

    // MARK: - التحميل

    func loadTargets() {
        Task {
            do {
                targets = try await makeTargets()
                if selectedTarget == nil { selectedTargetId = targets.first?.id }   // الافتراضي: داخل الصلاحية
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func makeTargets() async throws -> [SimulatorTarget] {
        switch audience {
        case .parent: try await parentTargets()
        case .driver(let busId): try await driverTargets(currentBusId: busId)
        }
    }

    // ولي الأمر: طفله الحقيقي، وطالب من نفس الحافلة لولي أمر ثاني
    private func parentTargets() async throws -> [SimulatorTarget] {
        guard let ownChild = try await family.children(ofParent: MockData.currentParentId).first else { return [] }
        var targets = [SimulatorTarget(id: ownChild.id, profile: ownChild.profile,
                                       title: L10n.tr("\(ownChild.profile.displayName) — طفلك"),   // مترجم حسب لغة التطبيق
                                       hint: L10n.tr("المفروض يطلع تنبيه خلال ثواني"))]   // مترجم حسب لغة التطبيق
        if let other = try await studentDirectory.students(onBus: ownChild.profile.busId)
            .sorted(by: { $0.value.name < $1.value.name })
            .first(where: { $0.value.parentId != MockData.currentParentId }) {
            targets.append(SimulatorTarget(id: other.key, profile: other.value,
                                           title: L10n.tr("\(other.value.displayName) — طفل ولي أمر آخر (اختبار)"),   // مترجم حسب لغة التطبيق
                                           hint: L10n.tr("المفروض ما يطلع تنبيه، لأن الطفل مو لك")))   // مترجم حسب لغة التطبيق
        }
        return targets
    }

    // السائق: طالب من حافلته، وطالب من أول حافلة ثانية
    private func driverTargets(currentBusId: String?) async throws -> [SimulatorTarget] {
        var targets: [SimulatorTarget] = []
        if let currentBusId, let student = try await firstStudent(onBus: currentBusId) {
            targets.append(SimulatorTarget(id: student.id, profile: student.profile,
                                           title: L10n.tr("\(student.profile.displayName) — في حافلتك"),   // مترجم حسب لغة التطبيق
                                           hint: L10n.tr("المفروض يوصلك التنبيه")))   // مترجم حسب لغة التطبيق
        }
        if let otherBusId = try await driverDirectory.allBuses().keys.sorted().first(where: { $0 != currentBusId }),
           let student = try await firstStudent(onBus: otherBusId) {
            targets.append(SimulatorTarget(id: student.id, profile: student.profile,
                                           title: L10n.tr("\(student.profile.displayName) — حافلة ثانية (اختبار: لازم ما يوصلك تنبيه)"),   // مترجم حسب لغة التطبيق
                                           hint: L10n.tr("المفروض ما يوصلك شي، لأن الطالب مو في حافلتك")))   // مترجم حسب لغة التطبيق
        }
        return targets
    }

    // أول طالب بالترتيب الأبجدي في حافلة
    private func firstStudent(onBus busId: String) async throws -> (id: String, profile: StudentProfile)? {
        try await studentDirectory.students(onBus: busId)
            .sorted { $0.value.name < $1.value.name }
            .first
            .map { (id: $0.key, profile: $0.value) }
    }

    // MARK: - نقاط التفتيش

    // مرور الطالب المختار — المسجّل يتحقق من حالته: صحيح يغيّر مكانه، غير متوقع يكتب anomaly
    func pass(_ checkpoint: CheckpointKind, _ direction: PassDirection) {
        guard let target = selectedTarget else { return }
        perform(success: nil) {
            let outcome = try await self.recorder.record(self.newPass(for: target.id, target.profile, checkpoint, direction))
            self.statusMessage = self.describe(outcome, name: target.profile.displayName, checkpoint: checkpoint)
        }
    }

    // طالبين يمرون من باب الباص مع بعض: قراءات الهوائيين متداخلة، والاتجاه ينحسب لكل واحد لحاله
    func passTogether() {
        guard let target = selectedTarget else { return }
        perform(success: nil) {
            let pair = try await self.twoStudents(onBus: target.profile.busId, including: target.id)
            let passes = try await self.checkpointLog.fetchRecentPasses()
            let reads = pair.enumerated().flatMap { index, student in                        // متداخلة بفرق ربع ثانية
                self.antennaReads(for: student.id, direction: self.validBusDoorDirection(of: student.id, passes: passes), offset: Double(index) * 0.25)
            }
            var results: [String] = []
            for detected in PassDirectionDetector().passes(from: reads) {
                guard let student = pair.first(where: { $0.id == detected.studentId }) else { continue }
                let outcome = try await self.recorder.record(self.newPass(for: student.id, student.profile, .busDoor, detected.direction))
                results.append(self.describe(outcome, name: student.profile.displayName, checkpoint: .busDoor))
            }
            self.statusMessage = results.joined(separator: "\n")
        }
    }

    // الاتجاه المنطقي عند باب الباص حسب مكان الطالب الحين (داخل لو برّا، طالع لو راكب)
    private func validBusDoorDirection(of studentId: String, passes: [IdentifiedCheckpointPass]) -> PassDirection {
        StudentLocationResolver().timeline(of: studentId, passes: passes, day: DayFormatter.today).location.isOnBus ? .out : .in
    }

    // قراءتين: in = خارجي ثم داخلي ، out = العكس
    private func antennaReads(for studentId: String, direction: PassDirection, offset: TimeInterval) -> [AntennaRead] {
        let order: [AntennaPosition] = direction == .in ? [.outer, .inner] : [.inner, .outer]
        return order.enumerated().map { AntennaRead(studentId: studentId, antenna: $1, time: offset + Double($0)) }
    }

    private func twoStudents(onBus busId: String, including studentId: String) async throws -> [IdentifiedStudent] {
        let onBus = try await studentDirectory.students(onBus: busId).sorted { $0.value.name < $1.value.name }
        let first = onBus.first { $0.key == studentId }
        let second = onBus.first { $0.key != studentId }
        return [first, second].compactMap { $0 }.map { IdentifiedStudent(id: $0.key, profile: $0.value) }
    }

    private func newPass(for studentId: String, _ profile: StudentProfile, _ checkpoint: CheckpointKind, _ direction: PassDirection) -> NewCheckpointPass {
        NewCheckpointPass(studentId: studentId, checkpoint: checkpoint, direction: direction,
                          busId: profile.busId, schoolId: profile.schoolId ?? "")
    }

    private func describe(_ outcome: RecordOutcome, name: String, checkpoint: CheckpointKind) -> String {
        switch outcome {
        case .moved(let location): L10n.tr("انسجّل: \(name) ← \(location.status(isFemale: false, arrivedHomeToday: true).title)")   // مترجم حسب لغة التطبيق
        case .anomaly: L10n.tr("قراءة غير متوقعة لـ \(name) عند \(checkpoint.displayName) — انكتب anomaly وما تغيّرت حالته")   // مترجم حسب لغة التطبيق
        }
    }

    // MARK: - حساس المقاعد وإنهاء الرحلة

    // يبدّل وزن المقاعد بين فاضي و٢٥ كجم (مجموع، بدون مقعد مخصص)
    func toggleSeatWeight() {
        guard let busId = selectedTarget?.profile.busId else { return }
        let newValue = !seatsOccupied
        perform(success: newValue ? L10n.tr("حساس المقاعد: ٢٥ كجم") : L10n.tr("حساس المقاعد: فاضي")) {   // مترجم حسب لغة التطبيق
            try await self.busStates.setSeatWeight(newValue ? Self.demoSeatWeightKg : 0, forBus: busId)
            self.seatsOccupied = newValue
        }
    }
    private static let demoSeatWeightKg = 25.0         // وزن طفل تقريبًا

    // "إنهاء الرحلة": نفس TripEndService اللي يستخدمه زر السائق
    func endTrip() {
        guard let busId = selectedTarget?.profile.busId else { return }
        perform(success: nil) {
            let reported = try await self.tripEnder.endTrip(busId: busId)
            self.statusMessage = reported.isEmpty ? L10n.tr("الحافلة فاضية — ما فيه طفل منسي") : L10n.tr("طفل منسي: انرسل للسائق (\(reported.count))")   // مترجم حسب لغة التطبيق
        }
    }

    // MARK: - المهل

    // "تجاوز المهلة الآن": يكتب كل التنبيهات المعلّقة فورًا (تصعيد، نزل وما دخل، طلع وما ركب)
    func skipTimeouts() {
        perform(success: L10n.tr("انكتبت التنبيهات المعلّقة")) {   // مترجم حسب لغة التطبيق
            let students = try await self.studentDirectory.allStudents()
            let immediate = DerivedAlertWriter(publisher: self.eventPublisher,
                                               policy: CheckpointAlertPolicy(escalationTimeout: 0, missedEntryTimeout: 0, missedBoardingTimeout: 0))
            try await immediate.writeDueAlerts(passes: try await self.checkpointLog.fetchRecentPasses(),
                                               events: try await self.eventFeed.fetchRecentEvents(),
                                               studentIds: Set(students.keys), studentBus: students.mapValues(\.busId), now: Date())
        }
    }

    // MARK: - بدء يوم جديد

    func requestNewDay() { isConfirmingNewDay = true }  // يطلع التأكيد أول

    // بعد التأكيد: يمسح مرور اليوم والتنبيهات ووزن المقاعد، ويرجّع كل الطلاب للبيت
    func startNewDay() {
        perform(success: nil) {
            let count = try await self.dayReset.startNewDay()
            self.seatsOccupied = false
            self.statusMessage = L10n.tr("بدأ يوم جديد: انمسحت المرورات والتنبيهات ووزن المقاعد، و\(count) طالب رجعوا للبيت. أعيدي تشغيل Wokwi عشان يتزامن")   // مترجم حسب لغة التطبيق
        }
    }

    // "ولي أمر سجّل غياب" — بلاغ اليوم للطالب المختار
    func reportAbsence() {
        guard let target = selectedTarget else { return }
        let report = AbsenceReport(studentId: target.id, busId: target.profile.busId, date: DayFormatter.today,
                                   tripName: "الذهاب والعودة", reason: "")
        perform(success: L10n.tr("انسجّل غياب: \(target.profile.displayName)")) {   // مترجم حسب لغة التطبيق
            try await self.absenceRegistry.submit(report)
        }
    }

    // تشغيل عملية وحدة مع حالة الأزرار والرسائل (بدل تكرارها في كل زر)
    // success = nil: العملية نفسها تكتب الرسالة
    private func perform(success: String?, _ operation: @escaping () async throws -> Void) {
        Task {
            isSending = true
            defer { isSending = false }
            do {
                try await operation()
                if let success { statusMessage = success }
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription  // رسالة عربية من TripServiceError
            }
        }
    }
}
#endif
