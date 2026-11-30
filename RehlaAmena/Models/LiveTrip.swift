import Foundation                                      // نحتاجه لـ Codable

// حالة الرحلة اللي يرسلها ESP32 والباص إلى /trip في Firebase
struct LiveTrip: Codable {
    var boarded = false                                // مرّر الطالب بطاقته؟
    var boardedAt: String?                             // وقت الركوب
    var seated = false                                 // حساس الوزن أكد الجلوس؟
    var seatedAt: String?                              // وقت الجلوس
    var arrived = false                                // وصل المدرسة؟
    var arrivedAt: String?                             // وقت الوصول
    var absent: Bool?                                  // ولي الأمر بلّغ عن غياب؟
    var weightKg: Double?                              // قراءة حساس الوزن
    var lat: Double?                                   // خط عرض الباص
    var lng: Double?                                   // خط طول الباص
    var speedKmh: Double?                              // سرعة الباص كم/س
    var updatedAt: String?                             // وقت آخر موقع وصل (ISO8601)
    var source: String?                                // مصدر الموقع (باص حي أو رحلة معادة)
    var alert: String?                                 // كود تنبيه الحساسات (SensorAlertCode)
}
