// بلاغ غياب يرسله ولي الأمر — ينكتب في /absences ويوصل للسائق
struct AbsenceReport {
    let studentId: String                              // الطالب الغائب
    let busId: String                                  // حافلته
    let date: String                                   // يوم الغياب yyyy-MM-dd
    let tripName: String                               // أي رحلة (ذهاب/عودة)
    let reason: String                                 // السبب (ممكن فاضي)
}

// رسالة سريعة لقائد المركبة
struct LeaderMessage {
    let senderName: String                             // اسم المرسل
    let text: String                                   // نص الرسالة
}
