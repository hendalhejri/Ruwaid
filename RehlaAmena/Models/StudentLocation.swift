import Foundation                                      // Date

// مكان الطالب: يُستنتج من آخر مرور صحيح اليوم
// ذهاب:  home → onBus → offBus → atSchool
// عودة:  atSchool → offSchool → onBusReturn → home
enum StudentLocation: Equatable, CaseIterable {
    case home                                          // في البيت (بداية كل يوم ونهايته)
    case onBus                                         // في الباص — رحلة الذهاب
    case offBus                                        // نزل من الباص ولم يدخل المدرسة بعد
    case atSchool                                      // داخل المدرسة
    case offSchool                                     // طلع من المدرسة ولم يركب الباص بعد
    case onBusReturn                                   // في الباص — رحلة العودة

    var isOnBus: Bool { self == .onBus || self == .onBusReturn }   // داخل الباص (أي رحلة)
}

// انتقال صحيح غيّر مكان الطالب
struct LocationTransition: Equatable {
    let passId: String                                 // المرور اللي سببه
    let checkpoint: CheckpointKind                     // النقطة
    let direction: PassDirection                       // الاتجاه
    let from: StudentLocation                          // قبل
    let to: StudentLocation                            // بعد
    let timestamp: Double                              // وقته بالملي ثانية

    // الانتقال من رحلة العودة؟ (طلع من المدرسة، ركب للعودة، وصل البيت)
    var isReturnLeg: Bool { [.offSchool, .onBusReturn].contains(to) || (to == .home && from == .onBusReturn) }
}

// نتيجة إعادة تشغيل سلسلة مرور الطالب اليوم
struct LocationTimeline: Equatable {
    let location: StudentLocation                      // المكان الحالي
    let transitions: [LocationTransition]              // الانتقالات الصحيحة بالترتيب (للخط الزمني والتنبيهات)
    let anomalyPassIds: [String]                       // مرور ما يناسب حالة الطالب وقتها (ما غيّر الحالة)

    static let startOfDay = LocationTimeline(location: .home, transitions: [], anomalyPassIds: [])

    // بدأت رحلة العودة اليوم؟ (طلع من المدرسة)
    var isOnReturnLeg: Bool { transitions.contains { $0.to == .offSchool } }
}
