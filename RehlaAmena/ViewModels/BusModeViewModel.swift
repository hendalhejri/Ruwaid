import Foundation                                      // Date و String(format:)
import Combine                                         // ObservableObject و @Published

// منطق "وضع الباص": يستقبل مواقع الـ GPS ويرسلها لـ Firebase
@MainActor
final class BusModeViewModel: ObservableObject {
    @Published private(set) var isRunning = false              // الرحلة شغالة؟
    @Published private(set) var lastReading: LocationReading?  // آخر موقع وصل (ممكن ما وصل شي بعد)
    @Published private(set) var sentCount = 0                  // كم تحديث وصل Firebase
    @Published private(set) var errorMessage: String?          // آخر خطأ يظهر بالأحمر

    private let locationService: LocationProviding     // الـ GPS
    private let tripService: TripRemoteService         // Firebase
    private let screenAwake: ScreenAwakeControlling    // منع إطفاء الشاشة
    private var lastSentAt: Date = .distantPast        // زمن بعيد بالماضي عشان أول موقع ينرسل فورًا
    private var tripStartedAt: Date?                   // بداية الرحلة الحالية — لتنبيه "الحافلة متأخرة"

    // التطبيق يستخدم الخدمات الحقيقية؛ الاختبارات تقدر تمرر نسخ وهمية للـ init اللي تحت
    convenience init() {
        self.init(locationService: LocationService(), tripService: FirebaseTripService(), screenAwake: ScreenAwakeService())
    }

    init(locationService: LocationProviding,
         tripService: TripRemoteService,
         screenAwake: ScreenAwakeControlling) {
        self.locationService = locationService
        self.tripService = tripService
        self.screenAwake = screenAwake
        bindLocationUpdates()                          // نربط استقبال المواقع
    }

    // MARK: - نصوص الشاشة

    var statusTitle: String { isRunning ? L10n.tr("الرحلة شغالة") : L10n.tr("الرحلة متوقفة") }   // مترجم حسب لغة التطبيق
    var toggleButtonTitle: String { isRunning ? L10n.tr("إيقاف الرحلة") : L10n.tr("ابدأ الرحلة") }   // مترجم حسب لغة التطبيق
    var sentCountText: String { L10n.tr("تحديثات وصلت Firebase: \(sentCount)") }   // مترجم حسب لغة التطبيق

    // الإحداثيات بخمس خانات (nil لو ما وصل موقع)
    var coordinatesText: String? {
        lastReading.map { String(format: Config.BusMode.coordinateFormat, $0.latitude, $0.longitude) }
    }

    // هامش الخطأ بالمتر
    var accuracyText: String? {
        lastReading.map { L10n.tr("الدقة: ±\(Int($0.horizontalAccuracyMeters)) م") }   // مترجم حسب لغة التطبيق
    }

    // MARK: - التحكم

    // زر واحد يشغّل ويوقف
    func toggleTrip() {
        isRunning ? stop() : start()
    }

    func start() {
        locationService.startUpdates()                 // إذن + بدء الـ GPS
        screenAwake.setKeepsScreenAwake(true)          // الشاشة ما تنطفي
        isRunning = true
        tripStartedAt = Date()                         // بداية جديدة لحساب التأخير
        errorMessage = nil                             // نمسح أي خطأ قديم
    }

    func stop() {
        locationService.stopUpdates()                  // نوقف الـ GPS
        screenAwake.setKeepsScreenAwake(false)         // نرجّع الشاشة لوضعها
        isRunning = false
        tripStartedAt = nil
    }

    // MARK: - استقبال المواقع

    private func bindLocationUpdates() {
        locationService.onReading = { [weak self] reading in self?.handle(reading) }      // weak: نتجنب الدوران في الذاكرة
        locationService.onFailure = { [weak self] error in self?.errorMessage = error.localizedDescription }
    }

    // كل موقع جديد: نعرضه، ونرسله لو مر وقت كافي
    private func handle(_ reading: LocationReading) {
        lastReading = reading                          // يظهر في الشاشة حتى لو ما أرسلناه
        guard isSendIntervalElapsed else { return }    // ما مرت ٣ ثواني
        lastSentAt = Date()                            // نسجل وقت الإرسال
        Task { await send(reading) }                   // نرسل بدون تجميد الواجهة
    }

    private var isSendIntervalElapsed: Bool {
        Date().timeIntervalSince(lastSentAt) >= Config.BusMode.minimumSendInterval
    }

    // يرسل الموقع لـ Firebase ويحدّث العداد أو الخطأ
    private func send(_ reading: LocationReading) async {
        let update = TripLocationUpdate(latitude: reading.latitude,
                                        longitude: reading.longitude,
                                        speedKmh: reading.speedKmh,
                                        updatedAt: Date(),                         // وقت الإرسال
                                        source: Config.BusMode.locationSource,     // "bus-gps"
                                        elapsedTripMinutes: tripStartedAt.map { Date().timeIntervalSince($0) / 60 } ?? 0)
        do {
            try await tripService.updateTripLocation(update)
            sentCount += 1                             // نجح
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription  // الرسالة العربية من TripServiceError
        }
    }
}
