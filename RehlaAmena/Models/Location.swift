import Foundation                                      // نحتاجه لـ Date

// إحداثية بسيطة (بدون الاعتماد على CoreLocation في الطبقات العليا)
struct Coordinate {
    let latitude: Double                               // خط العرض
    let longitude: Double                              // خط الطول
}

// قراءة موقع وحدة من GPS الجوال
struct LocationReading {
    let latitude: Double                               // خط العرض
    let longitude: Double                              // خط الطول
    let speedKmh: Double                               // السرعة كم/س (صفر لو غير معروفة)
    let horizontalAccuracyMeters: Double               // هامش الخطأ بالمتر
}

// نقطة من رحلة مسجّلة في ملف CSV
struct TripPoint {
    let time: Date                                     // وقت تسجيل النقطة الأصلي
    let lat: Double                                    // خط العرض
    let lng: Double                                    // خط الطول
}

// تحديث موقع يُرسل إلى /trip في Firebase
struct TripLocationUpdate {
    let latitude: Double                               // خط العرض
    let longitude: Double                              // خط الطول
    let speedKmh: Double                               // السرعة كم/س
    let updatedAt: Date                                // وقت الإرسال
    let source: String                                 // مصدر الموقع
    let elapsedTripMinutes: Double                     // الوقت من بداية هذي الرحلة بالدقائق (لتنبيه "الحافلة متأخرة")
    var routeId: String? = nil                         // مسار الإعادة (ReplayRoute) — nil للباص الحي = نمسح الحقل
}
