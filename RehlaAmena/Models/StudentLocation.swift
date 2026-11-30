import Foundation                                      // Date

// أي رحلة الطالب فيها وهو داخل الباص
enum TripLeg: Equatable {
    case toSchool                                      // ذهاب: ركب من البيت
    case toHome                                        // عودة: ركب بعد ما طلع من المدرسة
}

// مكان الطالب: يُستنتج من آخر مرور صحيح اليوم
// home → onBus(ذهاب) → offBus → atSchool → offSchool → onBus(عودة) → home
enum StudentLocation: Equatable {
    case home                                          // في البيت (بداية كل يوم)
    case onBus(TripLeg)                                // داخل الباص
    case offBus                                        // نزل من الباص ولم يدخل المدرسة بعد
    case atSchool                                      // داخل المدرسة
    case offSchool                                     // طلع من المدرسة ولم يركب الباص بعد

    var isOnBus: Bool { if case .onBus = self { true } else { false } }
}

// انتقال صحيح غيّر مكان الطالب
struct LocationTransition: Equatable {
    let passId: String                                 // المرور اللي سببه
    let checkpoint: CheckpointKind                     // النقطة
    let direction: PassDirection                       // الاتجاه
    let from: StudentLocation                          // قبل
    let to: StudentLocation                            // بعد
    let timestamp: Double                              // وقته بالملي ثانية
}

// نتيجة إعادة تشغيل سلسلة مرور الطالب اليوم
struct LocationTimeline: Equatable {
    let location: StudentLocation                      // المكان الحالي
    let transitions: [LocationTransition]              // الانتقالات الصحيحة بالترتيب (للخط الزمني والتنبيهات)
    let anomalyPassIds: [String]                       // مرور ما يناسب حالة الطالب وقتها (ما غيّر الحالة)

    static let startOfDay = LocationTimeline(location: .home, transitions: [], anomalyPassIds: [])
}
