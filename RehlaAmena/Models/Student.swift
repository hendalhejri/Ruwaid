// طالب في لوحة المدرسة: بياناته ومكانه الحالي من نقاط التفتيش
struct Student: Identifiable {
    let id: String                                     // studentId في /data/students
    let name: String                                   // الاسم
    let grade: String                                  // الصف ("الثاني")
    let bus: String                                    // لوحة الحافلة
    let statusTitle: String                            // مكانه الحالي (أو "غائب اليوم")
    let statusKind: EventKind                          // لون الشارة
    let parentName: String?                            // اسم ولي الأمر — تحتاجه المدرسة للتواصل عند غياب أو طارئ
    let parentPhone: String?                           // جوال ولي الأمر — يظهر مع زر اتصال في صف الطالب
}
