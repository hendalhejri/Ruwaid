// نصوص نقاط التفتيش ومكان الطالب — بتصريف حسب جنس الطفل

// كلمات تتغير حسب جنس الطفل (ركب / ركبت)
struct GenderedWords {
    let isFemale: Bool

    var boarded: String { isFemale ? "ركبت" : "ركب" }
    var gotOff: String { isFemale ? "نزلت" : "نزل" }
    var entered: String { isFemale ? "دخلت" : "دخل" }
    var left: String { isFemale ? "طلعت" : "طلع" }
    var arrived: String { isFemale ? "وصلت" : "وصل" }
    var enterVerb: String { isFemale ? "تدخل" : "يدخل" }       // بعد "لم"
    var boardVerb: String { isFemale ? "تركب" : "يركب" }       // بعد "لم"
    var stillOnBus: String { isFemale ? "ما زالت" : "ما زال" }
    var absentToday: String { isFemale ? "غائبة اليوم" : "غائب اليوم" }
    var notBoarded: String { isFemale ? "لم تركب بعد" : "لم يركب بعد" }
}

extension LocationTransition {
    // "ركبت دانة الباص" ، "دخل سلمان المدرسة" ...
    func message(childName: String, isFemale: Bool) -> String {
        let words = GenderedWords(isFemale: isFemale)
        return switch to {
        case .onBus: "\(words.boarded) \(childName) الباص"
        case .offBus: "\(words.gotOff) \(childName) من الباص"
        case .atSchool: "\(words.entered) \(childName) المدرسة"
        case .offSchool: "\(words.left) \(childName) من المدرسة"
        case .onBusReturn: "\(words.boarded) \(childName) باص العودة"
        case .home: "\(words.arrived) \(childName) البيت"
        }
    }

    // تفاصيل صف النشاط: وين انقرت البطاقة
    var detail: String {
        switch checkpoint {
        case .busDoor: "قارئ باب الباص"
        case .schoolGate: "قارئ بوابة المدرسة"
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
        case .busDoor: "باب الباص"
        case .schoolGate: "بوابة المدرسة"
        }
    }
}

extension StudentLocation {
    // نص الحالة ونوعها (اللون) لولي الأمر والسائق والمدرسة
    func status(isFemale: Bool, arrivedHomeToday: Bool) -> (title: String, kind: EventKind) {
        let words = GenderedWords(isFemale: isFemale)
        return switch self {
        case .home: arrivedHomeToday ? ("\(words.arrived) البيت", .safe) : (words.notBoarded, .info)
        case .onBus: ("في الباص · ذهاب", .safe)
        case .offBus: ("\(words.gotOff) من الباص", .warning)                // لازم يدخل المدرسة
        case .atSchool: ("في المدرسة", .safe)
        case .offSchool: ("\(words.left) من المدرسة · بانتظار الباص", .warning)   // لازم يركب الباص
        case .onBusReturn: ("في الباص · عودة", .safe)                        // راكب للبيت
        }
    }

    // الرحلة اللي ينتمي لها المكان (للـ Serial والعرض)
    var tripTitle: String {
        switch self {
        case .home, .onBus, .offBus: "رحلة الذهاب"
        case .atSchool, .offSchool, .onBusReturn: "رحلة العودة"
        }
    }
}
