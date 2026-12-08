import Foundation                                      // الأنواع الأساسية
import Combine                                         // ObservableObject و @Published

// مصدر الحقيقة الوحيد لحالة الرحلة الحية — تشاركه كل شاشات ولي الأمر (أو كل شاشات المدرسة)
// يقرأ من Firebase كل ٣ ثواني، والشاشات تقرأ منه عن طريق @EnvironmentObject
@MainActor
final class LiveTripViewModel: ObservableObject {
    @Published var trip = LiveTrip()                   // موقع الحافلة (فاضي لين توصل قراءة حقيقية = موقع تجريبي في الخريطة)
    @Published private(set) var isLive = false         // صار true لما توصل أول قراءة — محجوز لحساسات ESP32 لاحقًا
    @Published private(set) var lastError: TripServiceError?   // آخر خطأ؛ ما ينعرض في الشاشات، يطبع في الـ console

    private let tripService: TripRemoteService         // التواصل مع Firebase (protocol عشان نقدر نبدله)
    private let errorLogger: ErrorLogging              // وين نسجل الأخطاء
    private let routeLoader: (ReplayRoute) -> TripFileLoading   // ملف كل مسار لحساب المسافة المتبقية "على المسار"
    private var loadedRoutes: [ReplayRoute: [TripPoint]] = [:]  // كل مسار ينقرى مرة وحدة بس (الملفات ثابتة)

    // المسار الشغّال من /trip/routeId (بدونه = GeoLife، مثل قبل)
    var currentRoute: ReplayRoute { ReplayRoute(routeId: trip.routeId) }

    // نقاط المسار الشغّال — فاضية لو الملف ناقص بدل ما نكسر الشاشة
    var routePoints: [TripPoint] {
        if let cached = loadedRoutes[currentRoute] { return cached }   // انقرى قبل
        let points = (try? routeLoader(currentRoute).loadTripPoints()) ?? []
        loadedRoutes[currentRoute] = points                            // نخزنه للمرات الجاية
        return points
    }

    // الـ Services تنمرر في init (Dependency Injection)
    // التطبيق يستخدم الخدمات الحقيقية؛ الاختبارات تقدر تمرر نسخ وهمية للـ init اللي تحت
    convenience init() {
        self.init(tripService: FirebaseTripService(), errorLogger: ConsoleErrorLogger(),
                  routeLoader: { TripFileLoader(fileName: $0.fileName) })   // ملف المسار من داخل التطبيق
    }

    init(tripService: TripRemoteService,
         errorLogger: ErrorLogging,
         routeLoader: @escaping (ReplayRoute) -> TripFileLoading) {
        self.tripService = tripService
        self.errorLogger = errorLogger
        self.routeLoader = routeLoader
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

    // MARK: - الأخطاء

    // يحفظ الخطأ ويطبعه في الـ console
    private func record(_ error: Error, context: String) {
        lastError = error as? TripServiceError         // نحفظه لو كان من نوعنا
        errorLogger.log(error, context: context)       // نطبعه
    }
}
