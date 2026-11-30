import Foundation                                      // الأنواع الأساسية
import Combine                                         // ObservableObject و @Published

// مصدر الحقيقة الوحيد لحالة الرحلة الحية — تشاركه كل شاشات ولي الأمر (أو كل شاشات المدرسة)
// يقرأ من Firebase كل ٣ ثواني، والشاشات تقرأ منه عن طريق @EnvironmentObject
@MainActor
final class LiveTripViewModel: ObservableObject {
    @Published var trip = MockData.liveTrip            // نبدأ بالبيانات التجريبية لين توصل قراءة حقيقية
    @Published private(set) var isLive = false         // صار true لما توصل أول قراءة — محجوز لحساسات ESP32 لاحقًا
    @Published private(set) var lastError: TripServiceError?   // آخر خطأ؛ ما ينعرض في الشاشات، يطبع في الـ console

    private let tripService: TripRemoteService         // التواصل مع Firebase (protocol عشان نقدر نبدله)
    private let absenceRegistry: AbsenceRegistry       // بلاغات الغياب في /absences (يقراها السائق)
    private let errorLogger: ErrorLogging              // وين نسجل الأخطاء

    // الـ Services تنمرر في init (Dependency Injection)
    // التطبيق يستخدم الخدمات الحقيقية؛ الاختبارات تقدر تمرر نسخ وهمية للـ init اللي تحت
    convenience init() {
        self.init(tripService: FirebaseTripService(), absenceRegistry: FirebaseAbsenceService(), errorLogger: ConsoleErrorLogger())
    }

    init(tripService: TripRemoteService,
         absenceRegistry: AbsenceRegistry,
         errorLogger: ErrorLogging) {
        self.tripService = tripService
        self.absenceRegistry = absenceRegistry
        self.errorLogger = errorLogger
    }

    // MARK: - التحديث الدوري

    // يقرأ حالة الرحلة كل فترة لين تنلغي المهمة (لما تختفي الشاشة)
    func startPolling() async {
        guard Config.Firebase.isConfigured else { return }   // بدون رابط نكتفي بالبيانات التجريبية
        while !Task.isCancelled {
            await refreshTrip()                                // قراءة وحدة
            guard await waitForNextRefresh() else { return }   // انلغت المهمة أثناء الانتظار
        }
    }

    // قراءة وحدة من Firebase
    private func refreshTrip() async {
        do {
            trip = try await tripService.fetchTrip()   // نحدّث الحالة
            isLive = true                              // وصلت قراءة حقيقية
            lastError = nil                            // ما فيه خطأ
        } catch {
            record(error, context: "قراءة الرحلة")     // نسجل ونكمل بآخر حالة معروفة
        }
    }

    // ينتظر الفترة؛ يرجع false لو انلغت المهمة
    private func waitForNextRefresh() async -> Bool {
        do {
            try await Task.sleep(for: Config.Polling.tripRefreshInterval)
            return true
        } catch {
            return false                               // Task.sleep يرمي فقط عند الإلغاء
        }
    }

    // MARK: - إجراءات ولي الأمر

    // يبلّغ عن غياب: نحدّث الشاشة فورًا ثم نرسل لـ Firebase
    // date: يوم الغياب بصيغة yyyy-MM-dd (اليوم أو غداً من النموذج)
    func reportAbsence(tripName: String, reason: String, date: String) async {
        trip.absent = true                             // الحالة تتغير مباشرة في كل الشاشات
        await markTripAbsent()                         // نعدّل /trip
        await submitAbsence(tripName: tripName, reason: reason, date: date)   // نضيف البلاغ لـ /absences
    }

    // العمليتين منفصلات: فشل وحدة ما يمنع الثانية (نفس السلوك القديم)
    private func markTripAbsent() async {
        do {
            try await tripService.markTripAbsent()
        } catch {
            record(error, context: "تعليم الغياب")
        }
    }

    private func submitAbsence(tripName: String, reason: String, date: String) async {
        let report = AbsenceReport(studentId: MockData.demoStudentId,         // طفل ولي الأمر الحالي
                                   busId: MockData.demoStudent.busId,         // حافلته (عشان يوصل لسائقها)
                                   date: date,
                                   tripName: tripName,
                                   reason: reason)
        do {
            try await absenceRegistry.submit(report)
        } catch {
            record(error, context: "إرسال بلاغ الغياب")
        }
    }

    // MARK: - الأخطاء

    // يحفظ الخطأ ويطبعه في الـ console
    private func record(_ error: Error, context: String) {
        lastError = error as? TripServiceError         // نحفظه لو كان من نوعنا
        errorLogger.log(error, context: context)       // نطبعه
    }
}
