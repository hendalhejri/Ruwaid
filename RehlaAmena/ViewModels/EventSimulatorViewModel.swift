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

// شاشة "محاكاة الأحداث" المؤقتة: تكتب أحداث وغياب في Firebase كأنها من الحساسات وأولياء الأمور
@MainActor
final class EventSimulatorViewModel: ObservableObject {
    @Published private(set) var targets: [SimulatorTarget] = []    // خياران: داخل الصلاحية وخارجها (اختبار)
    @Published var selectedTargetId: String?                       // الطفل المختار
    @Published private(set) var isSending = false                  // نعطّل الأزرار وقت الإرسال
    @Published private(set) var statusMessage: String?             // آخر عملية نجحت
    @Published private(set) var errorMessage: String?              // آخر خطأ (يظهر بالأحمر)

    let audience: SimulatorAudience                    // ولي أمر أو سائق
    let eventTypes = TripEventType.allCases            // زر لكل نوع

    private let eventPublisher: TripEventPublishing    // يكتب في /events
    private let absenceRegistry: AbsenceRegistry       // يكتب في /absences
    private let studentDirectory: StudentDirectory     // طلاب الحافلات
    private let driverDirectory: DriverDirectory       // الحافلات (عشان نلقى "حافلة ثانية")
    private let family: FamilyDirectory                // أطفال ولي الأمر الحالي

    convenience init(audience: SimulatorAudience) {
        self.init(audience: audience,
                  eventPublisher: FirebaseEventService(),
                  absenceRegistry: FirebaseAbsenceService(),
                  studentDirectory: FirebaseStudentService(),
                  driverDirectory: FirebaseDriverService(),
                  family: FamilyService())
    }

    init(audience: SimulatorAudience,
         eventPublisher: TripEventPublishing,
         absenceRegistry: AbsenceRegistry,
         studentDirectory: StudentDirectory,
         driverDirectory: DriverDirectory,
         family: FamilyDirectory) {
        self.audience = audience
        self.eventPublisher = eventPublisher
        self.absenceRegistry = absenceRegistry
        self.studentDirectory = studentDirectory
        self.driverDirectory = driverDirectory
        self.family = family
    }

    // MARK: - نصوص الشاشة

    var selectedTarget: SimulatorTarget? { targets.first { $0.id == selectedTargetId } }
    var canReportAbsence: Bool { if case .driver = audience { true } else { false } }   // زر الغياب للسائق فقط
    var canSend: Bool { selectedTarget != nil && !isSending }

    // ملاحظة لو السائق ما له حافلة اليوم
    var missingBusNote: String? {
        if case .driver(nil) = audience { return "ما لك حافلة فعّالة اليوم — اختيار «في حافلتك» غير متاح" }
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
                                       title: "\(ownChild.profile.name) — طفلك",
                                       hint: "المفروض يطلع تنبيه خلال ثواني")]
        if let other = try await studentDirectory.students(onBus: ownChild.profile.busId)
            .sorted(by: { $0.value.name < $1.value.name })
            .first(where: { $0.value.parentId != MockData.currentParentId }) {
            targets.append(SimulatorTarget(id: other.key, profile: other.value,
                                           title: "\(other.value.name) — طفل ولي أمر آخر (اختبار)",
                                           hint: "المفروض ما يطلع تنبيه، لأن الطفل مو لك"))
        }
        return targets
    }

    // السائق: طالب من حافلته، وطالب من أول حافلة ثانية
    private func driverTargets(currentBusId: String?) async throws -> [SimulatorTarget] {
        var targets: [SimulatorTarget] = []
        if let currentBusId, let student = try await firstStudent(onBus: currentBusId) {
            targets.append(SimulatorTarget(id: student.id, profile: student.profile,
                                           title: "\(student.profile.name) — في حافلتك",
                                           hint: "المفروض يوصلك التنبيه"))
        }
        if let otherBusId = try await driverDirectory.allBuses().keys.sorted().first(where: { $0 != currentBusId }),
           let student = try await firstStudent(onBus: otherBusId) {
            targets.append(SimulatorTarget(id: student.id, profile: student.profile,
                                           title: "\(student.profile.name) — حافلة ثانية (اختبار: لازم ما يوصلك تنبيه)",
                                           hint: "المفروض ما يوصلك شي، لأن الطالب مو في حافلتك"))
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

    // MARK: - الإرسال

    func simulate(_ type: TripEventType) {
        guard let target = selectedTarget else { return }
        perform(success: "انرسل: \(type.simulatorTitle) — \(target.profile.name)") {
            try await self.eventPublisher.publish(type, studentId: target.id, busId: target.profile.busId, stopId: target.profile.stopId)
        }
    }

    // "ولي أمر سجّل غياب" — بلاغ اليوم للطالب المختار
    func reportAbsence() {
        guard let target = selectedTarget else { return }
        let report = AbsenceReport(studentId: target.id, busId: target.profile.busId, date: DayFormatter.today,
                                   tripName: "الذهاب والعودة", reason: "")
        perform(success: "انسجّل غياب: \(target.profile.name)") {
            try await self.absenceRegistry.submit(report)
        }
    }

    // تشغيل عملية وحدة مع حالة الأزرار والرسائل (بدل تكرارها في كل زر)
    private func perform(success: String, _ operation: @escaping () async throws -> Void) {
        Task {
            isSending = true
            defer { isSending = false }
            do {
                try await operation()
                statusMessage = success
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription  // رسالة عربية من TripServiceError
            }
        }
    }
}
#endif
