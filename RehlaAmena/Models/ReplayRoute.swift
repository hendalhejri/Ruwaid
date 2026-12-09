import Foundation                                      // الأنواع الأساسية

// المسارات اللي تقدر "إعادة رحلة حقيقية" تشغّلها — الاختيار ينكتب في /trip/routeId
// عشان جوال ولي الأمر يعرف أي مسار يحسب عليه الوقت المتبقي، وأي إحداثية محطة يستخدم لتنبيه الاقتراب
enum ReplayRoute: String, CaseIterable, Identifiable {
    case geolifeBeijing = "geolife"                    // رحلة باص حقيقية من Geolife (بكين) — الافتراضي
    case riyadhCar = "riyadh"                          // مسار مسجّل بسيارة في الرياض

    static let defaultRoute: ReplayRoute = .geolifeBeijing   // لو /trip ما فيه routeId (باص حي أو بيانات قديمة) نرجع لـ GeoLife
    static let defaultSelection = ReplayRoute(routeId: Config.TripReplay.defaultSelectedRouteId)   // اختيار الشاشة الافتراضي: الرياض

    var id: String { rawValue }                        // للـ ForEach في الـ Picker

    // من قيمة /trip/routeId — قيمة ناقصة أو غير معروفة = المسار الافتراضي (ما نكسر الحساب)
    init(routeId: String?) {
        self = routeId.flatMap(ReplayRoute.init(rawValue:)) ?? Self.defaultRoute
    }

    // اسم ملف CSV داخل التطبيق (time,lat,lng)
    var fileName: String {
        switch self {
        case .geolifeBeijing: Config.TripReplay.fileName                   // demo_bus_trip
        case .riyadhCar: Config.TripReplay.Riyadh.fileName                 // riyadh_trip
        }
    }

    // قيمة /trip/source — نفرّق بها الرحلة المعادة عن الباص الحي
    var source: String {
        switch self {
        case .geolifeBeijing: Config.TripReplay.replaySource               // "geolife-replay" (ما تغيّرت)
        case .riyadhCar: Config.TripReplay.Riyadh.replaySource             // "riyadh-replay"
        }
    }

    // نص الاختيار في شاشة الإعادة
    var title: String {
        switch self {
        case .geolifeBeijing: L10n.tr(key: Config.TripReplay.geolifeTitle)               // "رحلة باص حقيقية — GeoLife (بكين)"
        case .riyadhCar: L10n.tr(key: Config.TripReplay.Riyadh.title)                    // "مسار مسجّل في الرياض (سيارة)"
        }
    }

    // سطر المصدر تحت عنوان الشاشة
    var credit: String {
        switch self {
        case .geolifeBeijing: L10n.tr(key: Config.TripReplay.geolifeCredit)              // "بيانات Geolife — Microsoft Research"
        case .riyadhCar: L10n.tr(key: Config.TripReplay.Riyadh.credit)                   // تسجيل GPS حقيقي بسيارة
        }
    }

    // إحداثيات محطات تتبدّل وقت هذا المسار بس (stopId → إحداثية) — Firebase نفسه ما يتغيّر
    // GeoLife: ولا شي (محطات bus_1 في Firebase أصلًا على مسار GeoLife)
    // الرياض: محطة دانة (stop_01) عند ~٧٠٪ من طول المسار، عشان يشتغل تنبيه ٥٠٠ م
    var stopOverrides: [String: Coordinate] {
        switch self {
        case .geolifeBeijing: [:]
        case .riyadhCar: [Config.TripReplay.Riyadh.parentStopId:
                            Coordinate(latitude: Config.TripReplay.Riyadh.parentStopLat,
                                       longitude: Config.TripReplay.Riyadh.parentStopLng)]
        }
    }

    // ذيل مفتاح تنبيه "الحافلة قريبة": GeoLife بدون ذيل (نفس المفتاح القديم)، والرياض له مفتاحه
    // عشان لو انعرض GeoLife قبله بنفس اليوم، تنبيه الرياض يطلع بعد
    var approachEventKeySuffix: String {
        self == Self.defaultRoute ? "" : "_\(rawValue)"
    }

    // يطبّق stopOverrides على محطات Firebase (الاسم يبقى كما هو، الإحداثية بس تتبدّل)
    func applyingStopOverrides(to stops: [String: Stop]) -> [String: Stop] {
        var result = stops                                                 // نسخة؛ ما نغيّر الأصل
        for (stopId, coordinate) in stopOverrides {
            result[stopId] = Stop(name: stops[stopId]?.name ?? stopId,      // نفس اسم الحي
                                  lat: coordinate.latitude, lng: coordinate.longitude,
                                  nameEn: stops[stopId]?.nameEn)            // ونفس اسمه الإنجليزي
        }
        return result
    }
}
