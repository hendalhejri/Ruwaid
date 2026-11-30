import Foundation                                      // Task
import Combine                                         // ObservableObject و @Published

// يربط أحداث الرحلة في Firebase بالتنبيهات: حدث جديد ← نتأكد إنه لطفل ولي الأمر ← نطلّع تنبيه
// يعيش طول ما ولي الأمر مسجّل دخول (ينشئه ParentTabView)
@MainActor
final class NotificationsViewModel: ObservableObject {
    @Published private(set) var isAuthorized = false   // وافق ولي الأمر على التنبيهات؟

    private let eventFeed: TripEventFeed               // مصدر الأحداث الجديدة
    private let studentDirectory: StudentDirectory     // أسماء الطلاب وأولياء أمورهم
    private let notifier: NotificationSending          // محلي الحين، Push بعدين
    private let errorLogger: ErrorLogging              // الأخطاء للـ console فقط
    private let parentId: String                       // ولي الأمر الحالي

    // التطبيق يستخدم الخدمات الحقيقية
    convenience init() {
        self.init(eventFeed: FirebaseEventService(),
                  studentDirectory: FirebaseStudentService(),
                  notifier: LocalNotificationService(),
                  errorLogger: ConsoleErrorLogger(),
                  parentId: MockData.currentParentId)
    }

    // الاختبارات تقدر تمرر خدمات وهمية
    init(eventFeed: TripEventFeed,
         studentDirectory: StudentDirectory,
         notifier: NotificationSending,
         errorLogger: ErrorLogging,
         parentId: String) {
        self.eventFeed = eventFeed
        self.studentDirectory = studentDirectory
        self.notifier = notifier
        self.errorLogger = errorLogger
        self.parentId = parentId
    }

    // MARK: - التشغيل

    // يطلب الإذن (بعد تسجيل الدخول) ثم يفحص الأحداث كل فترة لين تنلغي المهمة
    func start() async {
        await requestAuthorization()
        guard Config.Firebase.isConfigured else { return }   // بدون Firebase ما فيه أحداث
        while !Task.isCancelled {
            await processNewEvents()                           // فحص واحد
            guard await waitForNextCheck() else { return }     // انلغت المهمة
        }
    }

    // يطلب إذن التنبيهات؛ لو رفض نسجل ونكمل (ما نغيّر أي شاشة)
    private func requestAuthorization() async {
        do {
            isAuthorized = try await notifier.requestAuthorization()
            if !isAuthorized { errorLogger.log(NotificationServiceError.permissionDenied, context: "إذن التنبيهات") }
        } catch {
            errorLogger.log(error, context: "إذن التنبيهات")
        }
    }

    // ينتظر الفترة؛ يرجع false لو انلغت المهمة
    private func waitForNextCheck() async -> Bool {
        do {
            try await Task.sleep(for: Config.Polling.eventsRefreshInterval)
            return true
        } catch {
            return false                               // Task.sleep يرمي فقط عند الإلغاء
        }
    }

    // MARK: - معالجة الأحداث

    // فحص واحد: يقرأ الأحداث الجديدة ويعالجها بالترتيب (مو private عشان الاختبارات تشغّل دورة وحدة)
    func processNewEvents() async {
        do {
            for event in try await eventFeed.fetchNewEvents() {
                await handle(event)                    // كل حدث لحاله: فشل واحد ما يوقف الباقي
            }
        } catch {
            errorLogger.log(error, context: "قراءة الأحداث")
        }
    }

    // حدث واحد: نجيب الطالب، نتأكد إنه يخص ولي الأمر، ونرسل التنبيه
    private func handle(_ event: IdentifiedTripEvent) async {
        do {
            guard let student = try await studentDirectory.student(withId: event.record.studentId),
                  belongsToCurrentParent(student) else { return }   // طالب غير معروف أو لولي أمر ثاني
            try await notifier.send(makeNotification(for: event, childName: student.name))
        } catch {
            errorLogger.log(error, context: "تنبيه الحدث \(event.id)")
        }
    }

    private func belongsToCurrentParent(_ student: StudentProfile) -> Bool {
        student.parentId == parentId
    }

    // الحدث → تنبيه جاهز
    private func makeNotification(for event: IdentifiedTripEvent, childName: String) -> AppNotification {
        AppNotification(id: event.id,                                              // مفتاح الحدث = ما يتكرر
                        title: Config.Notifications.title,                         // "رحلة آمنة"
                        body: event.record.type.notificationMessage(childName: childName),
                        isUrgent: event.record.type.isUrgent)                      // عاجل لو بقي في الحافلة
    }
}
