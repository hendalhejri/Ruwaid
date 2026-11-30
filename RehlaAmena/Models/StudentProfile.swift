// بيانات طالب من /data/students/{studentId} (القراءة من Firebase تصير في FirebaseStudentService)
struct StudentProfile {
    let name: String                                   // اسم الطفل (يظهر في نص التنبيه)
    let parentId: String                               // معرّف ولي الأمر صاحب الطفل
    let busId: String                                  // حافلته — السائق يشوف بس طلاب حافلته
    let stopId: String                                 // محطته (اسمها في /data/stops)
    var grade: String?                                 // صفه — في Firebase ينحفظ رقم مثل 2
    var stopName: String?                              // اسم نقطة التوقف لو انحفظ مع الطالب (بيانات العرض)
}
