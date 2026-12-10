import Foundation                                      // LocalizedStringResource لـ L10n.tr (الترجمة)

// نصوص نقاط التفتيش ومكان الطالب — بتصريف حسب جنس الطفل

// كلمات تتغير حسب جنس الطفل (ركب / ركبت)
struct GenderedWords {
    let isFemale: Bool

    var boarded: String { isFemale ? L10n.tr("ركبت") : L10n.tr("ركب") }   // مترجم حسب لغة التطبيق
    var gotOff: String { isFemale ? L10n.tr("نزلت") : L10n.tr("نزل") }   // مترجم حسب لغة التطبيق
    var entered: String { isFemale ? L10n.tr("دخلت") : L10n.tr("دخل") }   // مترجم حسب لغة التطبيق
    var left: String { isFemale ? L10n.tr("طلعت") : L10n.tr("طلع") }   // مترجم حسب لغة التطبيق
    var arrived: String { isFemale ? L10n.tr("وصلت") : L10n.tr("وصل") }   // مترجم حسب لغة التطبيق
    var enterVerb: String { isFemale ? L10n.tr("تدخل") : L10n.tr("يدخل") }       // بعد "لم"
    var boardVerb: String { isFemale ? L10n.tr("تركب") : L10n.tr("يركب") }       // بعد "لم"
    var stillOnBus: String { isFemale ? L10n.tr("ما زالت") : L10n.tr("ما زال") }   // مترجم حسب لغة التطبيق
    var absentToday: String { isFemale ? L10n.tr("غائبة اليوم") : L10n.tr("غائب اليوم") }   // مترجم حسب لغة التطبيق
    var notBoarded: String { isFemale ? L10n.tr("لم تركب بعد") : L10n.tr("لم يركب بعد") }   // مترجم حسب لغة التطبيق
    var late: String { isFemale ? L10n.tr("متأخرة") : L10n.tr("متأخر") }                 // للوصول بعد تنبيه المهلة
    var absent: String { isFemale ? L10n.tr("غائبة") : L10n.tr("غائب") }                 // بلاغ الغياب عند السائق: غائب / غائبة
}

extension LocationTransition {
    // "ركبت دانة الباص" ، "دخل سلمان المدرسة" ...
    func message(childName: String, isFemale: Bool) -> String {
        let words = GenderedWords(isFemale: isFemale)
        return switch to {
        case .onBus: L10n.tr("\(words.boarded) \(childName) الباص")   // مترجم حسب لغة التطبيق
        case .offBus: L10n.tr("\(words.gotOff) \(childName) من الباص")   // مترجم حسب لغة التطبيق
        case .atSchool: L10n.tr("\(words.entered) \(childName) المدرسة")   // مترجم حسب لغة التطبيق
        case .offSchool: L10n.tr("\(words.left) \(childName) من المدرسة")   // مترجم حسب لغة التطبيق
        case .onBusReturn: L10n.tr("\(words.boarded) \(childName) باص العودة")   // مترجم حسب لغة التطبيق
        case .home: L10n.tr("\(words.arrived) \(childName) البيت")   // مترجم حسب لغة التطبيق
        }
    }

    // تفاصيل صف النشاط: وين انقرت البطاقة
    var detail: String {
        switch checkpoint {
        case .busDoor: L10n.tr("قارئ باب الباص")   // مترجم حسب لغة التطبيق
        case .schoolGate: L10n.tr("قارئ بوابة المدرسة")   // مترجم حسب لغة التطبيق
        }
    }

    var iconName: String {
        switch to {
        case .onBus, .offBus, .onBusReturn: "bus"
        case .atSchool, .offSchool: "graduationcap"
        case .home: "house.fill"
        }
    }
}

extension CheckpointKind {
    // اسم النقطة في الرسائل
    var displayName: String {
        switch self {
        case .busDoor: L10n.tr("باب الباص")   // مترجم حسب لغة التطبيق
        case .schoolGate: L10n.tr("بوابة المدرسة")   // مترجم حسب لغة التطبيق
        }
    }
}

extension StudentLocation {
    // نص الحالة ونوعها (اللون) لولي الأمر والسائق والمدرسة
    func status(isFemale: Bool, arrivedHomeToday: Bool) -> (title: String, kind: EventKind) {
        let words = GenderedWords(isFemale: isFemale)
        return switch self {
        case .home: arrivedHomeToday ? (L10n.tr("\(words.arrived) البيت"), .safe) : (words.notBoarded, .info)   // مترجم حسب لغة التطبيق
        case .onBus: (L10n.tr("في الباص · ذهاب"), .safe)   // مترجم حسب لغة التطبيق
        case .offBus: (L10n.tr("\(words.gotOff) من الباص"), .warning)                // لازم يدخل المدرسة
        case .atSchool: (L10n.tr("في المدرسة"), .safe)   // مترجم حسب لغة التطبيق
        case .offSchool: (L10n.tr("\(words.left) من المدرسة · بانتظار الباص"), .warning)   // لازم يركب الباص
        case .onBusReturn: (L10n.tr("في الباص · عودة"), .safe)                        // راكب للبيت
        }
    }
}
