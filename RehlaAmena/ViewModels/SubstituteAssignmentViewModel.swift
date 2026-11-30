#if DEBUG   // أداة عرض فقط — ما تنبني في نسخة المتجر (Release)
import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// قسم "تكليف سائق بديل" في المحاكاة — يمثّل شاشة إدارة المدرسة في النموذج الأولي
@MainActor
final class SubstituteAssignmentViewModel: ObservableObject {
    // مدة التكليف
    enum Duration: CaseIterable {
        case oneDay                                    // اليوم فقط
        case oneWeek                                   // من اليوم لمدة أسبوع

        var title: String {
            switch self {
            case .oneDay: "يوم"
            case .oneWeek: "أسبوع"
            }
        }

        var extraDays: Int {
            switch self {
            case .oneDay: Config.Substitute.oneDayLength
            case .oneWeek: Config.Substitute.oneWeekLength
            }
        }
    }

    @Published private(set) var buses: [(id: String, profile: BusProfile)] = []   // الحافلات مرتبة
    @Published var selectedBusId: String?                          // الحافلة المختارة
    @Published var duration: Duration = .oneDay                   // المدة
    @Published private(set) var substituteDriver: IdentifiedDriver?   // السائق الاحتياطي (isSubstitute)
    @Published private(set) var drivers: [IdentifiedDriver] = []   // للأسماء
    @Published private(set) var isWorking = false                  // نعطّل الأزرار
    @Published private(set) var statusMessage: String?             // آخر نجاح
    @Published private(set) var errorMessage: String?              // آخر خطأ

    private let driverDirectory: DriverDirectory       // /data/drivers و /data/buses

    convenience init() {
        self.init(driverDirectory: FirebaseDriverService())
    }

    init(driverDirectory: DriverDirectory) {
        self.driverDirectory = driverDirectory
    }

    // MARK: - نصوص الشاشة

    private var selectedBus: BusProfile? { buses.first { $0.id == selectedBusId }?.profile }

    func busLabel(for bus: (id: String, profile: BusProfile)) -> String {
        bus.profile.plate ?? bus.profile.number ?? bus.id             // اللوحة أو الرقم أو المفتاح
    }

    var assignButtonTitle: String {
        "تكليف \(substituteDriver?.profile.name ?? "السائق البديل")"
    }

    // التكليف الحالي للحافلة المختارة
    var currentAssignmentText: String {
        guard let substitute = selectedBus?.substitute, !substitute.driverId.isEmpty else { return "لا يوجد سائق بديل لهذه الحافلة" }
        let name = drivers.first { $0.id == substitute.driverId }?.profile.name ?? substitute.driverId
        return "مكلّف: \(name) من \(DayFormatter.displayText(for: substitute.from)) حتى \(DayFormatter.displayText(for: substitute.to))"
    }

    var canAssign: Bool { selectedBusId != nil && substituteDriver != nil && !isWorking }
    var canCancel: Bool { !(selectedBus?.substitute?.driverId.isEmpty ?? true) && !isWorking }

    // MARK: - الإجراءات

    func load() {
        run(success: nil) { try await self.reload() }
    }

    // يكلّف البديل من اليوم لمدة يوم أو أسبوع
    func assign() {
        guard let busId = selectedBusId, let driver = substituteDriver else { return }
        let assignment = SubstituteAssignment(driverId: driver.id,
                                              from: DayFormatter.today,
                                              to: DayFormatter.string(daysFromToday: duration.extraDays))
        run(success: "تم تكليف \(driver.profile.name ?? driver.id)") {
            try await self.driverDirectory.setSubstitute(assignment, forBus: busId)
            try await self.reload()
        }
    }

    // يرجع الحافلة لسائقها الأساسي (نفس صيغة Firebase: قيم فاضية)
    func cancel() {
        guard let busId = selectedBusId else { return }
        run(success: "تم إلغاء التكليف") {
            try await self.driverDirectory.setSubstitute(SubstituteAssignment(driverId: "", from: "", to: ""), forBus: busId)
            try await self.reload()
        }
    }

    private func reload() async throws {
        buses = try await driverDirectory.allBuses().map { (id: $0.key, profile: $0.value) }.sorted { $0.id < $1.id }
        drivers = try await driverDirectory.allDrivers()
        substituteDriver = drivers.first { $0.profile.isSubstitute }   // أول سائق احتياطي (driver_4)
        if selectedBusId == nil { selectedBusId = buses.first?.id }
    }

    // تشغيل عملية مع حالة الأزرار والرسائل
    private func run(success: String?, _ operation: @escaping () async throws -> Void) {
        Task {
            isWorking = true
            defer { isWorking = false }
            do {
                try await operation()
                if let success { statusMessage = success }
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
#endif
