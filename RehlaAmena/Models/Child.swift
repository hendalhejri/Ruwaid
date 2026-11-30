// بيانات الطفل كما تعرضها شاشات ولي الأمر
struct Child: Identifiable {
    let id: String                                     // studentId في /data/students
    let name: String                                   // الاسم الكامل
    let initial: String                                // الحرف الأول للصورة الرمزية
    let grade: String                                  // الصف كامل: "الصف الثاني الابتدائي"
    let shortGrade: String                             // الصف مختصر: "الصف الثاني"
    let school: String                                 // المدرسة
    let bus: String                                    // رقم الباص
    let card: String                                   // حالة البطاقة
    let seat: String                                   // رقم المقعد
    let pickup: String                                 // نقطة الركوب ووقتها
}
