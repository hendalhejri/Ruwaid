import Foundation                                      // Date

// طالب في قائمة السائق: بيانات الطالب + ولي أمره + حالته اليوم
struct DriverStudent: Identifiable {
    let id: String                                     // معرّف الطالب
    let name: String                                   // الاسم
    let grade: String?                                 // الصف
    let stopName: String?                              // نقطة التوقف
    let isAbsentToday: Bool                            // غائب اليوم؟ (عشان ما يوقف عند بيته)
    let locationTitle: String                          // مكانه الحالي من نقاط التفتيش (أو "غائب")
    let locationKind: EventKind                        // لون الشارة
    let parentName: String?                            // اسم ولي الأمر
    let parentPhone: String?                           // جواله
}

// نوع تنبيه السائق
enum DriverAlertKind {
    case childLeftOnBus                                // طفل ما زال داخل الحافلة (عاجل)
    case absence                                       // بلاغ غياب
    case anomaly                                       // قراءة غير متوقعة عند نقطة تفتيش
}

// تنبيه في سجل السائق
struct DriverAlert: Identifiable {
    let id: String                                     // مفتاح الحدث أو البلاغ في Firebase
    let kind: DriverAlertKind                          // نوعه
    let studentName: String                            // اسم الطفل
    let occurredAt: Date                               // وقت الحدث
    let absenceDate: String?                           // يوم الغياب (للبلاغات فقط)
    var checkpoint: CheckpointKind? = nil              // النقطة (للقراءة غير المتوقعة)
    var isFemale: Bool = false                         // لتصريف نص التنبيه (ما زال / ما زالت)
}
