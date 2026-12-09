// بيانات طالب من /data/students/{studentId} (القراءة من Firebase تصير في FirebaseStudentService)
struct StudentProfile {
    let name: String                                   // اسم الطفل (يظهر في نص التنبيه)
    let parentId: String                               // معرّف ولي الأمر صاحب الطفل
    let busId: String                                  // حافلته — السائق يشوف بس طلاب حافلته
    let stopId: String                                 // محطته (اسمها في /data/stops)
    var grade: String?                                 // صفه — في Firebase ينحفظ رقم مثل 2
    var gender: String? = nil                          // "ذكر" أو "أنثى" (لتصريف الأفعال: ركب / ركبت)
    var schoolId: String? = nil                        // مدرسته (اسمها في /data/schools)
    var tagId: String? = nil                           // رقم بطاقة UHF
    var status: String? = nil                          // home | onBus | atSchool (يكتبها ESP32)
    var nameEn: String? = nil                          // الاسم بالإنجليزي (اختياري) — لعرض الواجهة الإنجليزية بس

    var displayName: String { L10n.display(arabic: name, english: nameEn) }   // الاسم المعروض حسب اللغة
}
