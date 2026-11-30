import Foundation                                      // نحتاجه لـ UUID

// حالة رحلة في السجل
enum TripStatus {
    case done                                          // اكتملت
    case pending                                       // لم تبدأ
    case absent                                        // غياب
}

// رحلة وحدة في يوم من السجل
struct HistoryTrip: Identifiable {
    let id = UUID()                                    // معرّف فريد
    let label: String                                  // الذهاب / العودة
    let value: String                                  // الأوقات أو الوصف
    let status: TripStatus                             // الحالة
}

// يوم في السجل وفيه رحلاته
struct HistoryDay: Identifiable {
    let id = UUID()                                    // معرّف فريد
    let title: String                                  // عنوان اليوم
    let trips: [HistoryTrip]                           // رحلات اليوم
}

// ملخص السجل أعلى الشاشة
struct HistorySummary {
    let completedTrips: String                         // عدد الرحلات المكتملة
    let absences: String                               // عدد أيام الغياب
    let alerts: String                                 // عدد التنبيهات
}
