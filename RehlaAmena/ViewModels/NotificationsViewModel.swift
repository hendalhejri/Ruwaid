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
    private let checkpointLog: CheckpointLog           // مرور الأطفال عند نقاط التفتيش
    private let newPassesFilter: NewItemsFilter        // المرورات الجديدة فقط (مؤشر خاص)
    private let resolver = StudentLocationResolver()   // صحيح ولا غير متوقع

    // التطبيق يستخدم الخدمات الحقيقية
    convenience init() {
        self.init(eventFeed: FirebaseEventService(),
                  studentDirectory: FirebaseStudentService(),
                  notifier: LocalNotificationService(),
                  errorLogger: ConsoleErrorLogger(),
                  parentId: MockData.currentParentId,
                  checkpointLog: FirebaseCheckpointService(),
                  passCursor: UserDefaultsEventCursorStore(key: Config.Events.parentCheckpointCursorKey))
    }

    // الاختبارات تقدر تمرر خدمات وهمية
    init(eventFeed: TripEventFeed,
         studentDirectory: StudentDirectory,
         notifier: NotificationSending,
         errorLogger: ErrorLogging,
         parentId: String,
         checkpointLog: CheckpointLog,
         passCursor: EventCursorStoring) {
        self.eventFeed = eventFeed
        self.studentDirectory = studentDirectory
        self.notifier = notifier
        self.errorLogger = errorLogger
        self.parentId = parentId
        self.checkpointLog = checkpointLog
        self.newPassesFilter = NewItemsFilter(cursorStore: passCursor)
    }

    // MARK: - التشغيل

    // يطلب الإذن (بعد تسجيل الدخول) ثم يفحص الأحداث كل فترة لين تنلغي المهمة
    func start() async {
        await requestAuthorization()
        guard Config.Firebase.isConfigured else { return }   // بدون Firebase ما فيه أحداث
        while !Task.isCancelled {
            await processNewEvents()                           // فحص واحد: التنبيهات
            await processNewPasses()                           // والمرور (ركب، نزل، دخل...)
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

    // حدث واحد: يخص ولي الأمر (حسب نوعه) ولطفله؟ نرسل التنبيه
    private func handle(_ event: IdentifiedTripEvent) async {
        guard CheckpointAlertPolicy.audience(for: event.record).contains(.parent) else { return }   // مثل childLeftOnBus: للسائق أول
        do {
            guard let student = try await studentDirectory.student(withId: event.record.studentId),
                  belongsToCurrentParent(student) else { return }   // طالب غير معروف أو لولي أمر ثاني
            try await notifier.send(makeNotification(for: event, child: student))
        } catch {
            errorLogger.log(error, context: "تنبيه الحدث \(event.id)")
        }
    }

    private func belongsToCurrentParent(_ student: StudentProfile) -> Bool {
        student.parentId == parentId
    }

    // الحدث → تنبيه جاهز
    private func makeNotification(for event: IdentifiedTripEvent, child: StudentProfile) -> AppNotification {
        AppNotification(id: event.id,                                              // مفتاح الحدث = ما يتكرر
                        title: L10n.tr(key: Config.Notifications.title),                         // "رحلة آمنة"
                        body: event.record.type.notificationMessage(childName: child.displayName, isFemale: child.isFemale,
                                                                    lateMinutes: event.record.lateMinutes),   // "(متأخر ٣ دقائق)"
                        isUrgent: event.record.type.isUrgent)
    }

    // MARK: - المرور عند نقاط التفتيش

    // فحص واحد: المرورات الجديدة لأطفالي → "ركب الباص"، "نزل من الباص"، "دخل المدرسة"، "طلع من المدرسة"، "وصل البيت"
    func processNewPasses() async {
        do {
            let allPasses = try await checkpointLog.fetchRecentPasses()
            for pass in newPassesFilter.newItems(from: allPasses, timestamp: { $0.record.timestamp }) {
                try await notifyIfValidTransition(pass, allPasses: allPasses)
            }
        } catch {
            errorLogger.log(error, context: "مرور الأطفال")
        }
    }

    // القراءة غير المتوقعة ما توصل لولي الأمر (للسائق والمدرسة)
    private func notifyIfValidTransition(_ pass: IdentifiedCheckpointPass, allPasses: [IdentifiedCheckpointPass]) async throws {
        guard let student = try await studentDirectory.student(withId: pass.record.studentId),
              belongsToCurrentParent(student) else { return }                                     // أطفالي فقط
        let timeline = resolver.timeline(of: pass.record.studentId, passes: allPasses, day: DayFormatter.today)
        guard let transition = timeline.transitions.first(where: { $0.passId == pass.id }) else { return }
        try await notifier.send(AppNotification(id: "checkpoint_\(pass.id)",
                                                title: L10n.tr(key: Config.Notifications.title),
                                                body: transition.message(childName: student.displayName, isFemale: student.isFemale),
                                                isUrgent: false))
    }
}
