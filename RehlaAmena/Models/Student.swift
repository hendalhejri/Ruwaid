import Foundation                                      // نحتاجه لـ UUID

// حالة الطالب في رحلة اليوم
enum StudentStatus {
    case seated                                        // جالس في المقعد
    case boarded                                       // ركب بانتظار تأكيد الجلوس
    case notBoarded                                    // لم يركب
    case absent                                        // غائب
    case arrived                                       // وصل المدرسة
}

// طالب في قائمة المدرسة
struct Student: Identifiable {
    let id = UUID()                                    // معرّف فريد
    let name: String                                   // الاسم
    let grade: String                                  // الصف
    let bus: String                                    // رقم الباص
    let status: StudentStatus                          // حالته اليوم
}
