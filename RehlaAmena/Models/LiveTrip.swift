import Foundation                                      // نحتاجه لـ Codable

// /trip: التطبيق يقرأ منه موقع الحافلة بس (للخريطة) — باقي الحقول القديمة (boarded, seated, alert...) يتجاهلها
// مكان الطالب صار من /checkpoints، والغياب من /absences
struct LiveTrip: Codable {
    var lat: Double?                                   // خط عرض الباص
    var lng: Double?                                   // خط طول الباص
    var speedKmh: Double?                              // سرعة الباص كم/س
    var updatedAt: String?                             // وقت آخر موقع وصل (ISO8601)
    var source: String?                                // مصدر الموقع (باص حي أو رحلة معادة)
    var elapsedTripMinutes: Double?                    // الوقت من بداية الرحلة بالدقائق — لتنبيه "الحافلة متأخرة"
    var routeId: String?                               // أي مسار إعادة شغّال (geolife / riyadh) — nil = GeoLife
}
