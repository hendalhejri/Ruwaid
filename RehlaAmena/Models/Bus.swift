import Foundation                                      // نحتاجه لـ UUID

// باص من باصات المدرسة
struct Bus: Identifiable {
    let id = UUID()                                    // معرّف فريد
    let number: String                                 // رقم الباص
    let leader: String                                 // اسم قائد المركبة
    let area: String                                   // الحي
    let onBoard: Int                                   // عدد الطلاب الراكبين
    let total: Int                                     // إجمالي طلاب الباص
    let progress: Double                               // نسبة التقدم من 0 إلى 1
    let eta: String                                    // وقت الوصول المتوقع
    let needsAttention: Bool                           // هل يحتاج انتباه؟
}
