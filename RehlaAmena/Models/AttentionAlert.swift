import Foundation                                      // نحتاجه لـ UUID

// الإجراء اللي يقدر يسويه المستخدم من التنبيه
enum AlertAction {
    case map                                           // يفتح الخريطة
    case contactLeader                                 // يفتح التواصل مع القائد
    case reportAbsence                                 // يفتح بلاغ الغياب
    case callLeader                                    // يتصل بالقائد
}

// تنبيه يحتاج انتباه ولي الأمر أو المدرسة
struct AttentionAlert: Identifiable {
    let id = UUID()                                    // معرّف فريد
    let icon: String                                   // الأيقونة
    let title: String                                  // العنوان
    let detail: String                                 // التفاصيل
    let actionTitle: String                            // نص زر الإجراء
    let action: AlertAction                            // الإجراء
    let kind: EventKind                                // درجة الأهمية
}
