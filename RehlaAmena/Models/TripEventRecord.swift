import Foundation                                      // نحتاجه لـ Codable

// نوع حدث الرحلة كما ينكتب في /events — القيم النصية هي اللي تنحفظ في Firebase
enum TripEventType: String, Codable, CaseIterable {
    case boarded                                       // ركب الحافلة
    case droppedAtSchool                               // نزل عند المدرسة
    case droppedAtHome                                 // نزل عند البيت
    case childLeftOnBus                                // بقي داخل الحافلة بعد انتهاء الرحلة (عاجل)
    case busApproaching                                // الحافلة قربت من المحطة
    case childLeftOnBusEscalated                       // السائق ما تحقق خلال المهلة → للمدرسة وولي الأمر
    case anomaly                                       // قراءة غير متوقعة عند نقطة تفتيش → للسائق والمدرسة
    case missedSchoolEntry                             // نزل من الباص ولم يدخل المدرسة خلال المهلة
    case missedBusBoarding                             // طلع من المدرسة ولم يركب الباص خلال المهلة
}

// حدث واحد من /events/{eventId}
struct TripEventRecord: Decodable {
    let type: TripEventType                            // نوع الحدث
    let studentId: String                              // الطالب المعني
    let busId: String?                                 // الحافلة (اختياري عشان ما نرفض حدث ناقص)
    let stopId: String?                                // المحطة (اختياري)
    let timestamp: Double                              // وقت الحدث بالملي ثانية منذ ١٩٧٠
    var checkpoint: CheckpointKind? = nil              // النقطة (للقراءة غير المتوقعة)
    var causeEventId: String? = nil                    // الحدث الأصلي (للتصعيد)
    var resolvedAt: Double? = nil                      // متى ضغط السائق "تحققت من الحافلة"
}

// الحدث مع مفتاحه في Firebase (نستخدمه كمعرّف للتنبيه)
struct IdentifiedTripEvent {
    let id: String                                     // مفتاح الحدث في /events
    let record: TripEventRecord                        // محتواه
}
