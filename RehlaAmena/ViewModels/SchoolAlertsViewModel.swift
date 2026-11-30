import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// تنبيهات لوحة المدرسة: كل أحداث "طفل داخل الحافلة" اليوم لكل الحافلات، بأسماء /data/students الحقيقية
// (المدرسة دورها يسمح لها تشوف كل الحافلات)
@MainActor
final class SchoolAlertsViewModel: ObservableObject {
    @Published private(set) var alerts: [AttentionAlert] = []   // الأحدث أول

    private let eventFeed: TripEventFeed               // /events (للعرض فقط)
    private let studentDirectory: StudentDirectory     // الأسماء
    private let driverDirectory: DriverDirectory       // لوحات الحافلات
    private let errorLogger: ErrorLogging              // الأخطاء للـ console

    convenience init() {
        self.init(eventFeed: FirebaseEventService(), studentDirectory: FirebaseStudentService(),
                  driverDirectory: FirebaseDriverService(), errorLogger: ConsoleErrorLogger())
    }

    init(eventFeed: TripEventFeed, studentDirectory: StudentDirectory, driverDirectory: DriverDirectory, errorLogger: ErrorLogging) {
        self.eventFeed = eventFeed
        self.studentDirectory = studentDirectory
        self.driverDirectory = driverDirectory
        self.errorLogger = errorLogger
    }

    // يحدّث كل فترة لين تنلغي المهمة
    func start() async {
        guard Config.Firebase.isConfigured else {
            alerts = MockData.schoolAlerts             // بدون Firebase: نفس البيانات التجريبية القديمة
            return
        }
        while !Task.isCancelled {
            await refresh()
            guard await waitForNextRefresh() else { return }
        }
    }

    // دورة وحدة (مو private عشان الاختبارات)
    func refresh() async {
        do {
            let today = DayFormatter.today
            let urgentToday = try await eventFeed.fetchRecentEvents()
                .filter { $0.record.type == .childLeftOnBus }
                .filter { DayFormatter.string(from: Date(millisecondsSince1970: $0.record.timestamp)) == today }
            alerts = try await makeAlerts(from: urgentToday.reversed())   // الأحدث أول
        } catch {
            errorLogger.log(error, context: "تنبيهات المدرسة")
        }
    }

    private func makeAlerts(from events: [IdentifiedTripEvent]) async throws -> [AttentionAlert] {
        guard !events.isEmpty else { return [] }       // ما نطلب الطلاب لو ما فيه تنبيهات
        let students = try await studentDirectory.allStudents()
        let buses = try await driverDirectory.allBuses()
        return events.map { event in
            let student = students[event.record.studentId]                              // nil = وزن بدون طالب معروف
            let busId = event.record.busId ?? student?.busId ?? ""
            return UrgentAlertFactory.schoolAlert(for: event.record.type, student: student, busLabel: buses[busId]?.plate ?? busId)
        }
    }

    private func waitForNextRefresh() async -> Bool {
        do {
            try await Task.sleep(for: Config.Polling.tripRefreshInterval)
            return true
        } catch {
            return false                               // انلغت المهمة
        }
    }
}
