import Foundation                                      // نحتاجه لـ Codable

// نوع حدث الرحلة كما ينكتب في /events — القيم النصية هي اللي تنحفظ في Firebase
// (الركوب والنزول والدخول والخروج صارت مرورات في /checkpoints، مو أحداث هنا)
enum TripEventType: String, Codable, CaseIterable {
    case childLeftOnBus                                // بقي داخل الحافلة بعد انتهاء الرحلة (عاجل)
    case busApproaching                                // الحافلة قربت من المحطة
    case childLeftOnBusEscalated                       // السائق ما تحقق خلال المهلة → للمدرسة وولي الأمر
    case anomaly                                       // قراءة غير متوقعة عند نقطة تفتيش → للسائق والمدرسة
    case missedSchoolEntry                             // نزل من الباص ولم يدخل المدرسة خلال المهلة
    case missedBusBoarding                             // طلع من المدرسة ولم يركب الباص خلال المهلة
    case lateSchoolEntry                               // ✅ دخل المدرسة بعد تنبيه missedSchoolEntry (يحله)
    case lateBusBoarding                               // ✅ ركب الباص بعد تنبيه missedBusBoarding (يحله)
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
    var resolvedAt: Double? = nil                      // متى انحل: السائق تحقق، أو الطالب وصل بعد تنبيه المهلة
    var lateMinutes: Int? = nil                        // كم دقيقة تأخر (لتنبيهات الوصول المتأخر)
}

// الحدث مع مفتاحه في Firebase (نستخدمه كمعرّف للتنبيه)
struct IdentifiedTripEvent {
    let id: String                                     // مفتاح الحدث في /events
    let record: TripEventRecord                        // محتواه
}
