import Foundation                                      // نحتاجه لـ UUID

// نوع النشاط أو التنبيه (يحدد لونه في الواجهة)
enum EventKind {
    case info                                          // معلومة عادية
    case safe                                          // كل شي تمام
    case warning                                       // يحتاج انتباه
    case important                                     // مهم جدًا
}

// نشاط في رحلة الطالب (ركب، جلس، وصل...)
struct TripEvent: Identifiable {
    let id = UUID()                                    // معرّف فريد للقوائم
    let icon: String                                   // اسم أيقونة SF Symbols
    let title: String                                  // العنوان
    let detail: String                                 // التفاصيل
    let time: String                                   // الوقت كنص
    let kind: EventKind                                // نوعه
}
