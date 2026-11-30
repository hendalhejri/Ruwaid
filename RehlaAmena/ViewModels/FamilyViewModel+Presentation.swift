import Foundation                                      // Date

// اللي تعرضه شاشات ولي الأمر من البيانات الحقيقية — بنفس نماذج الشاشات القديمة (Child, TripEvent, TripStepInfo)
extension FamilyViewModel {

    // MARK: - ولي الأمر

    var parentName: String { parent?.name ?? "" }                         // "ناصر العبدالله (وهمي)"
    var parentPhone: String { parent?.phone ?? "" }                       // جواله

    // MARK: - الأطفال

    // الطفل بصيغة الشاشات (نفس بطاقات Sketch)
    var childCards: [Child] { children.map(makeChild) }

    func child(withId id: String) -> Child? {
        children.first { $0.id == id }.map(makeChild)
    }

    private func makeChild(_ child: IdentifiedStudent) -> Child {
        let profile = child.profile
        return Child(id: child.id,
                     name: profile.name,
                     initial: String(profile.name.prefix(1)),                          // الحرف الأول
                     grade: "\(Self.gradeName(profile.grade)) الابتدائي",              // "الصف الثاني الابتدائي"
                     shortGrade: Self.gradeName(profile.grade),                        // "الصف الثاني"
                     school: profile.schoolId.flatMap { schoolNames[$0] } ?? "",
                     bus: buses[profile.busId]?.plate ?? profile.busId,                // لوحة الحافلة
                     card: profile.tagId.map { "مفعّلة · \($0)" } ?? "غير مسجّلة",     // بطاقة UHF
                     seat: "غير محدد",                                                 // ما فيه رقم مقعد في /data
                     pickup: stopNames[profile.stopId] ?? "")                          // اسم الحي
    }

    // رقم الصف → اسمه: 2 → "الصف الثاني" (ولو كان نص نعرضه كما هو)
    static func gradeName(_ grade: String?) -> String {
        let names = ["الأول", "الثاني", "الثالث", "الرابع", "الخامس", "السادس"]
        guard let grade else { return "" }
        guard let number = Int(grade), names.indices.contains(number - 1) else { return "الصف \(grade)" }
        return "الصف \(names[number - 1])"
    }

    // MARK: - حالة الطفل اليوم

    // نص الحالة ونوعها (اللون) لبطاقة الطفل وملفه
    func status(ofChild id: String) -> (title: String, kind: EventKind) {
        guard let child = children.first(where: { $0.id == id }) else { return ("", .info) }
        let words = GenderedWords(isFemale: child.profile.isFemale)
        if isAbsentToday(id) { return (words.absentToday, .info) }
        switch lastEventToday(of: id)?.record.type {
        case .droppedAtHome: return (words.arrivedHome, .safe)
        case .droppedAtSchool: return (words.arrivedSchool, .safe)
        default: break
        }
        switch child.profile.status {
        case StudentStatusValue.onBus: return ("في الباص", .safe)
        case StudentStatusValue.atSchool: return (words.arrivedSchool, .safe)
        default: return (words.notBoarded, .info)
        }
    }

    // خطوات الرحلة الثلاث في بطاقة الطفل (من أحداث اليوم و status)
    func steps(ofChild id: String) -> [TripStepInfo] {
        let boardedAt = timeToday(of: id, type: .boarded)
        let arrivedAt = timeToday(of: id, type: .droppedAtSchool)
        let status = children.first { $0.id == id }?.profile.status
        let isOnBusOrArrived = status == StudentStatusValue.onBus || status == StudentStatusValue.atSchool || arrivedAt != nil
        return [
            TripStepInfo(number: 1, title: "ركوب الباص",
                         time: boardedAt.map { "\($0) · بالبطاقة" } ?? "بانتظار البطاقة",
                         isDone: boardedAt != nil || isOnBusOrArrived),
            TripStepInfo(number: 2, title: "تأكيد الجلوس",
                         time: isOnBusOrArrived ? "مؤكد · حساس الوزن" : "بانتظار الحساس",
                         isDone: isOnBusOrArrived),
            TripStepInfo(number: 3, title: "الوصول للمدرسة",
                         time: arrivedAt ?? "متوقع ٧:١٥ ص",
                         isDone: arrivedAt != nil || status == StudentStatusValue.atSchool)
        ]
    }

    private func isAbsentToday(_ id: String) -> Bool {
        absences.contains { $0.record.studentId == id && $0.record.date == DayFormatter.today }
    }

    private func lastEventToday(of id: String) -> IdentifiedTripEvent? {
        eventsOn(day: DayFormatter.today).last { $0.record.studentId == id }
    }

    private func timeToday(of id: String, type: TripEventType) -> String? {
        eventsOn(day: DayFormatter.today).last { $0.record.studentId == id && $0.record.type == type }
            .map { Date(millisecondsSince1970: $0.record.timestamp).arabicShortTime }
    }

    // MARK: - النشاطات

    // نشاطات اليوم لكل الأطفال، الأحدث أول
    var todayEvents: [TripEvent] { activity(on: DayFormatter.today) }

    // نشاطات أمس (قسم "أمس" في التنبيهات)
    var yesterdayEvents: [TripEvent] { activity(on: DayFormatter.string(daysFromToday: -1)) }

    // آخر النشاطات في الرئيسية
    var recentEvents: [TripEvent] { Array(todayEvents.prefix(Config.Display.homeRecentEventsLimit)) }

    private func activity(on day: String) -> [TripEvent] {
        eventsOn(day: day).reversed().compactMap(makeTripEvent)
    }

    private func eventsOn(day: String) -> [IdentifiedTripEvent] {
        events.filter { DayFormatter.string(from: Date(millisecondsSince1970: $0.record.timestamp)) == day }
    }

    // حدث Firebase → صف نشاط (بتصريف حسب جنس الطفل)
    private func makeTripEvent(_ event: IdentifiedTripEvent) -> TripEvent? {
        guard let child = children.first(where: { $0.id == event.record.studentId }) else { return nil }
        let name = child.profile.name.components(separatedBy: " ").first ?? child.profile.name   // الاسم الأول
        let words = GenderedWords(isFemale: child.profile.isFemale)
        let time = Date(millisecondsSince1970: event.record.timestamp).arabicShortTime
        switch event.record.type {
        case .boarded:
            return TripEvent(icon: "creditcard", title: "\(words.boarded) \(name) الباص", detail: words.cardReadAtDoor, time: time, kind: .info)
        case .droppedAtSchool:
            return TripEvent(icon: "graduationcap", title: "\(words.arrived) \(name) المدرسة", detail: "\(words.arrived) بسلام", time: time, kind: .safe)
        case .droppedAtHome:
            return TripEvent(icon: "house.fill", title: "\(words.arrived) \(name) البيت", detail: "\(words.arrived) بسلام", time: time, kind: .safe)
        case .busApproaching:
            return TripEvent(icon: "bus", title: "الحافلة قريبة من محطة \(name)", detail: "على بعد دقائق", time: time, kind: .info)
        case .childLeftOnBus:
            return TripEvent(icon: "exclamationmark.triangle.fill", title: "\(name) \(words.stillOnBus) داخل الحافلة", detail: "أبلغنا قائد المركبة", time: time, kind: .important)
        case .childLeftOnBusEscalated, .anomaly, .missedSchoolEntry, .missedBusBoarding:
            return nil                                 // تنعرض من نقاط التفتيش (مرحلة واجهة ولي الأمر)
        }
    }

    // MARK: - يحتاج انتباهك

    // "طفل داخل الحافلة" اليوم لأطفالي — بأسمائهم الحقيقية (بدل تنبيهات /trip القديمة)
    var attentionAlerts: [AttentionAlert] {
        eventsOn(day: DayFormatter.today).reversed()
            .filter { $0.record.type == .childLeftOnBus }
            .compactMap { event in
                children.first { $0.id == event.record.studentId }
                    .map { UrgentAlertFactory.parentAlert(child: $0.profile) }
            }
    }

    var hasAttentionAlerts: Bool { !attentionAlerts.isEmpty }       // نقطة حمراء على الجرس
    var homeAlert: AttentionAlert? { attentionAlerts.first }         // التنبيه فوق آخر النشاطات
    var todayAttentionAlerts: [AttentionAlert] {                     // قسم "اليوم" في التنبيهات
        Array(attentionAlerts.prefix(Config.Display.notificationsTodayAlertsLimit))
    }

    // MARK: - قائد المركبة

    var leaderName: String { leader?.name ?? MockData.leaderName }                 // البيانات التجريبية لين يتحمّل
    var leaderInitial: String { String(leaderName.prefix(1)) }
    var leaderCallURL: URL { leader?.phone.flatMap { ContactLinks.call($0) } ?? ContactLinks.callLeader }           // اتصال
    var leaderMessageURL: URL { leader?.phone.flatMap { ContactLinks.message($0) } ?? ContactLinks.messageLeader }  // رسالة SMS
    var leaderSubtitle: String { "قائد المركبة · \(childCards.first?.bus ?? "")" }

    // رسائل سريعة للقائد باسم الطفل الأول وبتصريف جنسه
    var quickMessages: [String] {
        guard let child = children.first else { return [] }
        let name = child.profile.name.components(separatedBy: " ").first ?? child.profile.name
        let isFemale = child.profile.isFemale
        return [
            "\(name) \(isFemale ? "ستتأخر" : "سيتأخر") ٥ دقائق",
            "\(name) \(isFemale ? "لن تركب" : "لن يركب") الباص اليوم",
            "يرجى التأكد من جلوس \(name)",
            "سأستلم \(name) بنفسي اليوم"
        ]
    }
}

// قيم status في /data/students (نفس اللي يكتبها ESP32)
enum StudentStatusValue {
    static let onBus = "onBus"                         // داخل الحافلة
    static let atSchool = "atSchool"                   // في المدرسة
}

extension StudentProfile {
    var isFemale: Bool { gender == "أنثى" }            // لتصريف الأفعال
}

// كلمات تتغير حسب جنس الطفل (ركب / ركبت)
struct GenderedWords {
    let isFemale: Bool

    var boarded: String { isFemale ? "ركبت" : "ركب" }
    var arrived: String { isFemale ? "وصلت" : "وصل" }
    var cardReadAtDoor: String { isFemale ? "قُرئت بطاقتها عند الباب" : "قُرئت بطاقته عند الباب" }
    var stillOnBus: String { isFemale ? "ما زالت" : "ما زال" }
    var absentToday: String { isFemale ? "غائبة اليوم" : "غائب اليوم" }
    var notBoarded: String { isFemale ? "لم تركب بعد" : "لم يركب بعد" }
    var arrivedSchool: String { "\(arrived) المدرسة" }
    var arrivedHome: String { "\(arrived) البيت" }
}
