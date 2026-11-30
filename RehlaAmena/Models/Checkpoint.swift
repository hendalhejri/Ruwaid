// نقاط التفتيش: الطالب يمر منها بدون ما يسوي شي، وقارئ UHF يسجّل المرور

// النقطة
enum CheckpointKind: String, Codable, CaseIterable {
    case busDoor                                       // باب الباص
    case schoolGate                                    // بوابة المدرسة
}

// اتجاه المرور
enum PassDirection: String, Codable {
    case `in`                                          // داخل (ركب الباص / دخل المدرسة)
    case out                                           // طالع (نزل من الباص / طلع من المدرسة)
}

// مرور واحد كما ينحفظ في /checkpoints/{autoId}
struct CheckpointPass: Decodable {
    let studentId: String                              // الطالب
    let checkpoint: CheckpointKind                     // أي نقطة
    let direction: PassDirection                       // داخل أو طالع
    let busId: String?                                 // الحافلة (لباب الباص)
    let schoolId: String?                              // المدرسة (لبوابة المدرسة)
    let timestamp: Double                              // بالملي ثانية منذ ١٩٧٠
}

// المرور مع مفتاحه في Firebase
struct IdentifiedCheckpointPass {
    let id: String                                     // مفتاح المرور في /checkpoints
    let record: CheckpointPass                         // محتواه
}

// مرور جديد نكتبه (من المحاكاة أو ESP32) — الوقت يحطه خادم Firebase
struct NewCheckpointPass {
    let studentId: String                              // الطالب
    let checkpoint: CheckpointKind                     // النقطة
    let direction: PassDirection                       // الاتجاه
    let busId: String                                  // حافلته
    let schoolId: String                               // مدرسته
}
