import Foundation                                      // الأنواع الأساسية
import CoreLocation                                    // مكتبة أبل للوصول إلى GPS الجوال

// اللي يحتاجه BusModeViewModel من الـ GPS — ما يعرف شي عن CoreLocation
protocol LocationProviding: AnyObject {
    var onReading: ((LocationReading) -> Void)? { get set }        // ينادى مع كل موقع جديد
    var onFailure: ((LocationServiceError) -> Void)? { get set }   // ينادى لو صار خطأ
    func startUpdates()                                             // يبدأ الـ GPS
    func stopUpdates()                                              // يوقفه
}

// التنفيذ الحقيقي فوق CLLocationManager
// NSObject: مطلوب لأن CLLocationManagerDelegate بروتوكول من Objective-C
final class LocationService: NSObject, LocationProviding, CLLocationManagerDelegate {
    var onReading: ((LocationReading) -> Void)?        // يحطه الـ ViewModel
    var onFailure: ((LocationServiceError) -> Void)?   // يحطه الـ ViewModel

    private let manager = CLLocationManager()          // المسؤول عن تشغيل الـ GPS

    override init() {
        super.init()                                   // init حق NSObject أول
        configureManager()                             // نضبط الإعدادات
    }

    func startUpdates() {
        manager.requestWhenInUseAuthorization()        // رسالة الإذن (أول مرة فقط)
        manager.startUpdatingLocation()                // نبدأ نستقبل المواقع
    }

    func stopUpdates() {
        manager.stopUpdatingLocation()                 // نوقف الـ GPS ونوفر البطارية
    }

    // MARK: - CLLocationManagerDelegate

    // النظام يناديها مع كل موقع جديد
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }  // أحدث موقع؛ لو القائمة فاضية نطلع
        onReading?(makeReading(from: latest))              // نحوّله لنموذجنا ونسلّمه
    }

    // النظام يناديها لو صار خطأ (مثلًا رفض الإذن)
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        onFailure?(.updateFailed(underlying: error))       // نغلّفه بخطأنا
    }

    // MARK: - مساعدات

    private func configureManager() {
        manager.delegate = self                                    // المواقع تجيني أنا
        manager.desiredAccuracy = kCLLocationAccuracyBest          // أعلى دقة (مناسبة للباص)
        manager.distanceFilter = Config.BusMode.distanceFilterMeters // ما نبلّغ إلا بعد حركة ٥ أمتار
    }

    // CLLocation → LocationReading
    private func makeReading(from location: CLLocation) -> LocationReading {
        LocationReading(
            latitude: location.coordinate.latitude,                // خط العرض
            longitude: location.coordinate.longitude,              // خط الطول
            speedKmh: max(location.speed, 0) * Config.Units.kmhPerMeterPerSecond, // -1 تعني غير معروفة → صفر
            horizontalAccuracyMeters: location.horizontalAccuracy  // هامش الخطأ
        )
    }
}
