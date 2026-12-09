import Foundation                                      // Date و Task
import Combine                                         // ObservableObject و @Published

// منطق "إعادة رحلة حقيقية": يقرأ نقاط CSV ويرسلها لـ Firebase بالترتيب كأن الباص يمشي الآن
@MainActor
final class TripReplayViewModel: ObservableObject {
    @Published private(set) var points: [TripPoint] = []   // نقاط الرحلة
    @Published private(set) var currentIndex = 0           // رقم النقطة الحالية
    @Published private(set) var isRunning = false          // الإعادة شغالة؟
    @Published var speedMultiplier = Config.TripReplay.defaultSpeedMultiplier   // التسريع (يتغير من الـ Picker)
    @Published private(set) var sentCount = 0              // كم تحديث وصل Firebase
    @Published private(set) var lastError: Error?          // آخر خطأ — نحفظ الخطأ نفسه مو نصه
    var errorMessage: String? { lastError?.localizedDescription }   // النص يترجم وقت العرض بلغة التطبيق الحالية
    @Published var selectedRoute = ReplayRoute.defaultSelection {   // المسار المختار (الرياض افتراضيًا)
        didSet { if selectedRoute != oldValue { loadTrip() } }  // تغيّر = نقرأ ملفه ونرجع لأول نقطة
    }

    private let fileLoader: (ReplayRoute) -> TripFileLoading   // قارئ ملف كل مسار (الاختبارات تمرر نقاط وهمية)
    private let tripService: TripRemoteService         // Firebase
    private let distanceService: DistanceMeasuring     // حساب المسافة
    private var replayTask: Task<Void, Never>?         // نحفظ المهمة عشان نقدر نوقفها

    // التطبيق يستخدم الخدمات الحقيقية؛ الاختبارات تقدر تمرر نسخ وهمية للـ init اللي تحت
    convenience init() {
        self.init(fileLoader: { TripFileLoader(fileName: $0.fileName) },   // ملف المسار المختار من داخل التطبيق
                  tripService: FirebaseTripService(), distanceService: GeoDistanceService())
    }

    init(fileLoader: @escaping (ReplayRoute) -> TripFileLoading,
         tripService: TripRemoteService,
         distanceService: DistanceMeasuring) {
        self.fileLoader = fileLoader
        self.tripService = tripService
        self.distanceService = distanceService
    }

    // MARK: - نصوص وقيم الشاشة

    // نسبة التقدم 0…1 (نتجنب القسمة على صفر)
    var progress: Double {
        points.count > 1 ? Double(currentIndex) / Double(points.count - 1) : 0
    }

    var positionText: String { L10n.tr("النقطة \(currentIndex + 1) من \(points.count)") }   // مترجم حسب لغة التطبيق
    var sentCountText: String { L10n.tr("تحديثات وصلت Firebase: \(sentCount)") }   // مترجم حسب لغة التطبيق
    var toggleButtonTitle: String { isRunning ? L10n.tr("إيقاف") : L10n.tr("تشغيل الرحلة") }   // مترجم حسب لغة التطبيق
    var canStart: Bool { !points.isEmpty }             // الزر يتعطل لو الملف ما انقرى
    var speedOptions: [Double] { Config.TripReplay.speedMultiplierOptions }
    var routeOptions: [ReplayRoute] { ReplayRoute.allCases }   // GeoLife (بكين) ثم الرياض
    var creditText: String { selectedRoute.credit }    // مصدر المسار المختار تحت العنوان

    // MARK: - التحكم

    // يقرأ ملف المسار المختار ويرجع لبداية الرحلة
    func loadTrip() {
        do {
            points = try fileLoader(selectedRoute).loadTripPoints()   // ملف المسار المختار
            currentIndex = 0
            lastError = nil                            // ما فيه خطأ
        } catch {
            lastError = error                          // رسالة TripFileError تترجم وقت العرض
        }
    }

    func toggleReplay() {
        isRunning ? stop() : start()
    }

    func start() {
        guard canStart, !isRunning else { return }     // ما فيه نقاط أو شغالة أصلًا
        if hasReachedEnd { currentIndex = 0 }          // لو خلصت نبدأ من جديد
        isRunning = true
        replayTask = Task { await runReplay() }        // الحلقة في مهمة مستقلة
    }

    func stop() {
        replayTask?.cancel()                           // نطلب من المهمة تتوقف
        replayTask = nil
        isRunning = false
    }

    private var hasReachedEnd: Bool { currentIndex >= points.count - 1 }

    // MARK: - حلقة الإعادة

    // تمشي على النقاط وترسلها
    private func runReplay() async {
        var lastSentPointTime: Date?                   // وقت آخر نقطة أرسلناها (بتوقيت الرحلة الأصلي)
        while currentIndex < points.count, !Task.isCancelled {
            let point = points[currentIndex]
            if shouldSend(point, lastSentPointTime: lastSentPointTime) {
                await send(point, speedKmh: speedKmh(at: currentIndex))
                lastSentPointTime = point.time
            }
            if isLastPoint { break }                   // خلصت الرحلة
            let didFinishWaiting = await sleep(seconds: delayBeforeNextPoint())
            currentIndex += 1                          // ننتقل للنقطة اللي بعدها
            if !didFinishWaiting { break }             // انلغت أثناء الانتظار
        }
        isRunning = false                              // انتهت أو توقفت
    }

    private var isLastPoint: Bool { currentIndex == points.count - 1 }

    // نرسل لو أول نقطة أو آخر نقطة أو مر وقت كافي (بتوقيت الرحلة)
    private func shouldSend(_ point: TripPoint, lastSentPointTime: Date?) -> Bool {
        guard let lastSentPointTime, !isLastPoint else { return true }
        return point.time.timeIntervalSince(lastSentPointTime) >= Config.TripReplay.sendInterval * speedMultiplier
    }

    // الفرق الحقيقي للنقطة الجاية ÷ التسريع، محصور بين الحد الأدنى والأعلى
    private func delayBeforeNextPoint() -> TimeInterval {
        let realGap = points[currentIndex + 1].time.timeIntervalSince(points[currentIndex].time)
        let scaledGap = realGap / speedMultiplier
        return min(max(scaledGap, Config.TripReplay.minimumStepDelay), Config.TripReplay.maximumStepDelay)
    }

    // ينتظر؛ يرجع false لو انلغت المهمة
    private func sleep(seconds: TimeInterval) async -> Bool {
        do {
            try await Task.sleep(for: .seconds(seconds))
            return true
        } catch {
            return false
        }
    }

    // السرعة عند النقطة من المسافة والزمن بينها وبين اللي قبلها
    private func speedKmh(at index: Int) -> Double {
        guard index > 0 else { return 0 }              // أول نقطة ما لها سابقة
        let previous = points[index - 1]
        let current = points[index]
        let seconds = current.time.timeIntervalSince(previous.time)
        guard seconds > 0 else { return 0 }            // نتجنب القسمة على صفر
        let metersPerSecond = distanceService.distanceInMeters(from: previous, to: current) / seconds
        return metersPerSecond * Config.Units.kmhPerMeterPerSecond
    }

    // MARK: - الإرسال

    private func send(_ point: TripPoint, speedKmh: Double) async {
        let factor = Config.TripReplay.speedRoundingFactor
        let update = TripLocationUpdate(latitude: point.lat,
                                        longitude: point.lng,
                                        speedKmh: (speedKmh * factor).rounded() / factor,   // خانة عشرية وحدة
                                        updatedAt: Date(),                                   // الوقت الآن (مو وقت ٢٠٠٨)
                                        source: selectedRoute.source,                        // "geolife-replay" أو "riyadh-replay"
                                        elapsedTripMinutes: point.time.timeIntervalSince(points[0].time) / 60,   // مدة الرحلة الأصلية حتى هذي النقطة
                                        routeId: selectedRoute.rawValue)                     // جوال ولي الأمر يعرف المسار منه
        do {
            try await tripService.updateTripLocation(update)
            sentCount += 1
            lastError = nil                            // ما فيه خطأ
        } catch {
            lastError = error                          // تترجم وقت العرض
        }
    }
}

#if DEBUG                                              // أدوات العرض بس — ما تنبني في نسخة المتجر (Release)
// نسخة وحدة مشتركة: الإعادة تكمل في الخلفية لو تنقّلنا بين الشاشات (مثلًا لخريطة ولي الأمر)
extension TripReplayViewModel {
    static let shared = TripReplayViewModel()          // تعيش طول عمر التطبيق، وتوقف بس من زر الإيقاف أو آخر نقطة أو تسجيل الخروج

    // يقرأ الملف أول مرة بس — لو رجعنا للشاشة والنقاط محمّلة، نعرض التقدم الحالي بدل ما نرجع لأول نقطة
    func loadTripIfNeeded() {
        guard points.isEmpty else { return }           // محمّلة من قبل (الرحلة شغالة أو موقوفة بنصها) = ما نلمسها
        loadTrip()                                     // أول فتح للشاشة: نقرأ ملف المسار المختار
    }
}
#endif
