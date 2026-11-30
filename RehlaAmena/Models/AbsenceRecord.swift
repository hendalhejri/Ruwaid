// بلاغ غياب كما ينقرى من /absences/{absenceId}
struct AbsenceRecord: Decodable {
    let studentId: String                              // الطالب
    let busId: String                                  // حافلته
    let date: String                                   // يوم الغياب yyyy-MM-dd
    let reason: String?                                // السبب (اختياري)
    let trip: String?                                  // أي رحلة (اختياري)
    let createdAt: Double                              // وقت البلاغ بالملي ثانية منذ ١٩٧٠
}

// البلاغ مع مفتاحه في Firebase
struct IdentifiedAbsence {
    let id: String                                     // مفتاح البلاغ
    let record: AbsenceRecord                          // محتواه
}
