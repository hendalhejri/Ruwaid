import Foundation                                      // الأنواع الأساسية

// اللي تعرضه شاشات السائق — الشاشات تعرض بس
extension DriverSessionViewModel {

    // MARK: - الرئيسية

    // "حافلة رقم ١٢" لو فيه رقم، أو "حافلة أ ب ح 1001" من اللوحة، أو busId نفسه
    var busNumberText: String {
        if let number = bus?.number { return L10n.tr("حافلة رقم \(number)") }   // مترجم حسب لغة التطبيق
        if let plate = bus?.displayPlate { return L10n.tr("حافلة \(plate)") }   // مترجم حسب لغة التطبيق
        return busId.map { L10n.tr("حافلة \($0)") } ?? ""   // مترجم حسب لغة التطبيق
    }
    var schoolName: String { resolvedSchoolName ?? bus?.schoolName ?? "" }   // من /data/schools أو من الحافلة
    var driverName: String { driver?.displayName ?? L10n.tr("قائد المركبة") }                 // اسم السائق (أو وصف عام لو الاسم ناقص في Firebase)
    var driverPhone: String { driver?.phone ?? "" }                           // جواله

    var absentTodayCount: Int { students.filter(\.isAbsentToday).count }      // الغائبين اليوم
    var presentTodayCount: Int { students.count - absentTodayCount }          // الباقي حاضرين

    // عدد طلاب الحافلة: من studentCount في /data/buses، أو من القائمة لو ناقص
    var studentCount: Int { bus?.studentCount ?? roster.count }

    // شارة "سائق بديل حتى ٧ ديسمبر" — للبديل فقط
    var substituteBadgeText: String? {
        guard case .substitute(_, _, let until) = assignment else { return nil }
        return L10n.tr("سائق بديل حتى \(DayFormatter.displayText(for: until))")   // مترجم حسب لغة التطبيق
    }

    // ليش ما له حافلة اليوم — nil لو له حافلة فعّالة
    var unassignedMessage: String? {
        switch assignment {
        case .primary, .substitute: nil
        case .replacedBySubstitute(_, let until): L10n.tr("تم تكليف سائق بديل لحافلتك حتى \(DayFormatter.displayText(for: until))")   // مترجم حسب لغة التطبيق
        case .unassigned: L10n.tr("لا توجد حافلة مسندة لك اليوم")   // مترجم حسب لغة التطبيق
        }
    }

    var loadErrorMessage: String? {
        if case .failed(let message) = loadState { return message }
        return nil
    }

    var isLoading: Bool {
        if case .loading = loadState { return true }
        return false
    }

    // MARK: - طلاب حافلتي

    // الطلاب مع حالتهم اليوم وبيانات أولياء أمورهم، مرتبين بالاسم
    var students: [DriverStudent] {
        let absentIds = absentTodayStudentIds
        return roster
            .map { id, student in makeDriverStudent(id: id, student: student, isAbsent: absentIds.contains(id)) }
            .sorted { $0.name < $1.name }
    }

    // الطلاب اللي عندهم بلاغ غياب بتاريخ اليوم
    private var absentTodayStudentIds: Set<String> {
        let today = DayFormatter.today
        return Set(busAbsences.filter { $0.record.date == today }.map(\.record.studentId))
    }

    private func makeDriverStudent(id: String, student: StudentProfile, isAbsent: Bool) -> DriverStudent {
        let parent = parents[student.parentId]
        let timeline = StudentLocationResolver().timeline(of: id, passes: passes, day: DayFormatter.today)
        let status = isAbsent
            ? (title: GenderedWords(isFemale: student.isFemale).absentToday, kind: EventKind.info)
            : timeline.location.status(isFemale: student.isFemale, arrivedHomeToday: !timeline.transitions.isEmpty)
        return DriverStudent(id: id,
                             name: student.displayName,   // الاسم/اللوحة حسب اللغة
                             grade: student.grade.map(Self.displayGrade),
                             stopName: stopNames[student.stopId],                      // الاسم من /data/stops
                             isAbsentToday: isAbsent,
                             locationTitle: status.title,
                             locationKind: status.kind,
                             parentName: parent?.displayName,   // الاسم/اللوحة حسب اللغة
                             parentPhone: parent?.phone)
    }

    // الصف بأرقام عربية لو كان رقم: "2" → "٢"، وغير كذا كما هو
    private static func displayGrade(_ grade: String) -> String {
        Int(grade).map(\.arabic) ?? grade
    }

    // MARK: - سجل التنبيهات

    // الغياب + طفل داخل الحافلة، الأحدث أول
    var alerts: [DriverAlert] {
        let absenceAlerts = busAbsences.compactMap(makeAbsenceAlert)
        let busAlerts = busEvents.map(makeBusAlert)
        return (absenceAlerts + busAlerts).sorted { $0.occurredAt > $1.occurredAt }
    }

    var recentAlerts: [DriverAlert] {
        Array(alerts.prefix(Config.Display.driverHomeAlertsLimit))
    }

    // للشارة على تبويب التنبيهات: الطفل المنسي اللي ما انحل
    var urgentAlertsCount: Int { busEvents.filter { $0.record.type == .childLeftOnBus && $0.record.resolvedAt == nil }.count }
}
