import Foundation                                      // Date

// اللي تعرضه شاشات ولي الأمر من البيانات الحقيقية — بنفس نماذج الشاشات القديمة (Child, TripEvent, TripStepInfo)
extension FamilyViewModel {

    // MARK: - ولي الأمر

    var parentName: String { parent?.displayName ?? "" }                  // "ناصر العبدالله" / "Nasser Al-Abdullah" للعرض
    var parentNameForMessages: String { parent?.name ?? "" }               // الاسم العربي كما في Firebase — يروح مع رسائل القائد (بيانات)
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
                     name: profile.displayName,   // الاسم/اللوحة حسب اللغة
                     initial: String(profile.displayName.prefix(1)),                   // الحرف الأول من الاسم المعروض (س / S)
                     grade: L10n.tr("\(Self.gradeName(profile.grade)) الابتدائي"),              // "الصف الثاني الابتدائي"
                     shortGrade: Self.gradeName(profile.grade),                        // "الصف الثاني"
                     school: profile.schoolId.flatMap { schoolNames[$0] } ?? "",
                     bus: buses[profile.busId]?.displayPlate ?? profile.busId,         // لوحة الحافلة حسب اللغة
                     card: profile.tagId.map { L10n.tr("مفعّلة · \($0)") } ?? L10n.tr("غير مسجّلة"),     // بطاقة UHF
                     pickup: stopNames[profile.stopId] ?? "")                          // اسم الحي
    }

    // رقم الصف → اسمه: 2 → "الصف الثاني" (ولو كان نص نعرضه كما هو)
    static func gradeName(_ grade: String?) -> String {
        guard grade != nil else { return "" }                                  // ما فيه صف = فاضي (نفس القديم)
        return L10n.tr("الصف \(gradeOrdinal(grade))")                          // "الصف الثاني" / "Grade 2"
    }

    // رتبة الصف بدون كلمة "الصف": 2 → "الثاني" (لوحة المدرسة) — بدل ما نشيل "الصف " من النص، عشان تشتغل بالإنجليزي
    static func gradeOrdinal(_ grade: String?) -> String {
        let names = [L10n.tr("الأول"), L10n.tr("الثاني"), L10n.tr("الثالث"), L10n.tr("الرابع"), L10n.tr("الخامس"), L10n.tr("السادس")]   // مترجم حسب لغة التطبيق
        guard let grade else { return "" }                                     // ما فيه صف
        guard let number = Int(grade), names.indices.contains(number - 1) else { return grade }   // نص غير رقمي يظهر كما هو
        return names[number - 1]                                               // "الثاني" / "2"
    }

    // MARK: - المكان والخط الزمني (من /checkpoints)

    // سلسلة مرور الطفل اليوم → مكانه الحالي وانتقالاته
    func timeline(ofChild id: String) -> LocationTimeline {
        StudentLocationResolver().timeline(of: id, passes: passes, day: DayFormatter.today)
    }

    // نص الحالة ونوعها (اللون) لبطاقة الطفل وملفه
    func status(ofChild id: String) -> (title: String, kind: EventKind) {
        guard let child = children.first(where: { $0.id == id }) else { return ("", .info) }
        if isAbsentToday(id) { return (GenderedWords(isFemale: child.profile.isFemale).absentToday, .info) }
        let timeline = timeline(ofChild: id)
        return timeline.location.status(isFemale: child.profile.isFemale, arrivedHomeToday: !timeline.transitions.isEmpty)
    }

    // "رحلة الذهاب" أو "رحلة العودة" فوق بطاقة الطفل — العودة تبدأ لما يطلع من المدرسة
    func legTitle(ofChild id: String) -> String {
        timeline(ofChild: id).isOnReturnLeg ? L10n.tr("رحلة العودة") : L10n.tr("رحلة الذهاب")   // مترجم حسب لغة التطبيق
    }

    // ثلاث خطوات بالنقاط: الذهاب 🚌 ركب → 🚌 نزل → 🏫 دخل المدرسة ، وبعد ما يطلع: 🏫 طلع من المدرسة → 🚌 ركب → 🏠 وصل البيت
    func steps(ofChild id: String) -> [TripStepInfo] {
        let timeline = timeline(ofChild: id)
        let transitions = timeline.isOnReturnLeg ? timeline.transitions.filter(\.isReturnLeg) : timeline.transitions   // كل رحلة وأوقاتها
        let stages = timeline.isOnReturnLeg ? Self.returnStages : Self.morningStages
        return stages.enumerated().map { index, stage in
            let reachedAt = transitions.last { $0.to == stage.location }       // آخر مرة وصل لهالمكان
            let time = reachedAt.map { Date(millisecondsSince1970: $0.timestamp).arabicShortTime }
            return TripStepInfo(number: index + 1, title: stage.title, time: time ?? L10n.tr("لم يمر بعد"), isDone: reachedAt != nil)   // مترجم حسب لغة التطبيق
        }
    }

    // خطوة في الخط الزمني: عنوانها والمكان اللي يكمّلها
    private struct TimelineStage {
        let title: String
        let location: StudentLocation
    }

    private static var morningStages: [TimelineStage] { [   // var: تنحسب كل مرة بلغة التطبيق الحالية (let كانت تنحفظ بلغة أول مرة)
        TimelineStage(title: L10n.tr("🚌 ركب"), location: .onBus),   // مترجم حسب لغة التطبيق
        TimelineStage(title: L10n.tr("🚌 نزل"), location: .offBus),   // مترجم حسب لغة التطبيق
        TimelineStage(title: L10n.tr("🏫 دخل المدرسة"), location: .atSchool)   // مترجم حسب لغة التطبيق
    ] }

    private static var returnStages: [TimelineStage] { [   // نفس الشي لرحلة العودة
        TimelineStage(title: L10n.tr("🏫 طلع من المدرسة"), location: .offSchool),   // مترجم حسب لغة التطبيق
        TimelineStage(title: L10n.tr("🚌 ركب"), location: .onBusReturn),   // مترجم حسب لغة التطبيق
        TimelineStage(title: L10n.tr("🏠 وصل البيت"), location: .home)   // مترجم حسب لغة التطبيق
    ] }

    private func isAbsentToday(_ id: String) -> Bool {
        absences.contains { $0.record.studentId == id && $0.record.date == DayFormatter.today }
    }

    // MARK: - النشاطات

    // نشاطات اليوم لكل الأطفال (مرور + تنبيهات)، الأحدث أول
    var todayEvents: [TripEvent] { activity(on: DayFormatter.today) }

    // نشاطات أمس (قسم "أمس" في التنبيهات)
    var yesterdayEvents: [TripEvent] { activity(on: DayFormatter.string(daysFromToday: -1)) }

    // آخر النشاطات في الرئيسية
    var recentEvents: [TripEvent] { Array(todayEvents.prefix(Config.Display.homeRecentEventsLimit)) }

    private func activity(on day: String) -> [TripEvent] {
        let passRows = children.flatMap { child in
            StudentLocationResolver().timeline(of: child.id, passes: passes, day: day).transitions
                .map { (timestamp: $0.timestamp, row: makePassRow($0, child: child.profile)) }
        }
        let resolved = CheckpointAlertPolicy.resolvedEventIds(in: events)   // التنبيهات اللي انحلت
        let alertRows = events.filter { isOn(day, $0.record.timestamp) }
            .compactMap { event in childProfile(event.record.studentId).map {
                (timestamp: event.record.timestamp, row: makeAlertRow(event, child: $0, isResolved: resolved.contains(event.id)))
            } }
        return (passRows + alertRows).sorted { $0.timestamp > $1.timestamp }.map(\.row)   // الأحدث أول
    }

    private func makePassRow(_ transition: LocationTransition, child: StudentProfile) -> TripEvent {
        TripEvent(icon: transition.iconName,
                  title: transition.message(childName: Self.firstName(child.displayName), isFemale: child.isFemale),
                  detail: transition.detail,
                  time: Date(millisecondsSince1970: transition.timestamp).arabicShortTime,
                  kind: transition.to == .offBus || transition.to == .offSchool ? .info : .safe)
    }

    // isResolved: تنبيه مهلة وصل بعده الطالب → "✅ تم الحل" وما يبقى أحمر
    private func makeAlertRow(_ event: IdentifiedTripEvent, child: StudentProfile, isResolved: Bool) -> TripEvent {
        let type = event.record.type
        return TripEvent(icon: type.simulatorIcon,
                         title: type.notificationMessage(childName: Self.firstName(child.displayName), isFemale: child.isFemale,
                                                         lateMinutes: event.record.lateMinutes),
                         detail: isResolved ? L10n.tr("✅ تم الحل") : L10n.tr("أبلغنا المدرسة"),   // مترجم حسب لغة التطبيق
                         time: Date(millisecondsSince1970: event.record.timestamp).arabicShortTime,
                         kind: type.isLateResolution ? .safe : (type.isUrgent && !isResolved) ? .important : .info)
    }

    private func isOn(_ day: String, _ milliseconds: Double) -> Bool {
        DayFormatter.string(from: Date(millisecondsSince1970: milliseconds)) == day
    }

    private func childProfile(_ id: String) -> StudentProfile? {
        children.first { $0.id == id }?.profile
    }

    static func firstName(_ fullName: String) -> String {
        fullName.components(separatedBy: " ").first ?? fullName
    }

    // MARK: - يحتاج انتباهك

    // تنبيهات اليوم العاجلة لأطفالي (نزل وما دخل، طلع وما ركب، التصعيد) اللي ما انحلت — الأحدث أول
    var attentionAlerts: [AttentionAlert] {
        let resolved = CheckpointAlertPolicy.resolvedEventIds(in: events)   // وصل بعدها = تختفي
        return events.filter { isOn(DayFormatter.today, $0.record.timestamp) && $0.record.type.isUrgent && !resolved.contains($0.id) }
            .reversed()
            .compactMap { event in childProfile(event.record.studentId).map { UrgentAlertFactory.parentAlert(for: event.record.type, child: $0) } }
    }

    var hasAttentionAlerts: Bool { !attentionAlerts.isEmpty }       // نقطة حمراء على الجرس
    var homeAlert: AttentionAlert? { attentionAlerts.first }         // التنبيه فوق آخر النشاطات
    var todayAttentionAlerts: [AttentionAlert] {                     // قسم "اليوم" في التنبيهات
        Array(attentionAlerts.prefix(Config.Display.notificationsTodayAlertsLimit))
    }

    // MARK: - قائد المركبة

    var leaderName: String { leader?.displayName ?? MockData.leaderDisplayName }                 // البيانات التجريبية لين يتحمّل
    var leaderInitial: String { String(leaderName.prefix(1)) }
    var leaderCallURL: URL { leader?.phone.flatMap { ContactLinks.call($0) } ?? ContactLinks.callLeader }           // اتصال
    var leaderMessageURL: URL { leader?.phone.flatMap { ContactLinks.message($0) } ?? ContactLinks.messageLeader }  // رسالة SMS
    var leaderSubtitle: String { L10n.tr("قائد المركبة · \(childCards.first?.bus ?? "")") }   // مترجم حسب لغة التطبيق

    // رسائل سريعة للقائد باسم الطفل الأول وبتصريف جنسه
    var quickMessages: [String] {
        guard let child = children.first else { return [] }
        let name = child.profile.displayName.components(separatedBy: " ").first ?? child.profile.displayName
        let isFemale = child.profile.isFemale
        return [
            isFemale ? L10n.tr("\(name) ستتأخر ٥ دقائق") : L10n.tr("\(name) سيتأخر ٥ دقائق"),   // الجملة كاملة حسب الجنس
            isFemale ? L10n.tr("\(name) لن تركب الباص اليوم") : L10n.tr("\(name) لن يركب الباص اليوم"),   // الجملة كاملة حسب الجنس
            L10n.tr("يرجى التأكد من جلوس \(name)"),   // مترجم حسب لغة التطبيق
            L10n.tr("سأستلم \(name) بنفسي اليوم")   // مترجم حسب لغة التطبيق
        ]
    }
}

extension StudentProfile {
    var isFemale: Bool { gender == "أنثى" }            // لتصريف الأفعال
}
