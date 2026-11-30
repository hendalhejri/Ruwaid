import Foundation                                      // الأنواع الأساسية

// اللي تعرضه شاشات السائق — الشاشات تعرض بس
extension DriverSessionViewModel {

    // MARK: - الرئيسية

    // "حافلة رقم ١٢" لو فيه رقم، أو "حافلة أ ب ج 1001" من اللوحة، أو busId نفسه
    var busNumberText: String {
        if let number = bus?.number { return "حافلة رقم \(number)" }
        if let plate = bus?.plate { return "حافلة \(plate)" }
        return busId.map { "حافلة \($0)" } ?? ""
    }
    var schoolName: String { resolvedSchoolName ?? bus?.schoolName ?? "" }   // من /data/schools أو من الحافلة
    var driverName: String { driver?.name ?? "قائد المركبة" }                 // اسم السائق (أو وصف عام لو الاسم ناقص في Firebase)
    var driverPhone: String { driver?.phone ?? "" }                           // جواله

    var absentTodayCount: Int { students.filter(\.isAbsentToday).count }      // الغائبين اليوم
    var presentTodayCount: Int { students.count - absentTodayCount }          // الباقي حاضرين

    // عدد طلاب الحافلة: من studentCount في /data/buses، أو من القائمة لو ناقص
    var studentCount: Int { bus?.studentCount ?? roster.count }

    // شارة "سائق بديل حتى ٧ ديسمبر" — للبديل فقط
    var substituteBadgeText: String? {
        guard case .substitute(_, _, let until) = assignment else { return nil }
        return "سائق بديل حتى \(DayFormatter.displayText(for: until))"
    }

    // ليش ما له حافلة اليوم — nil لو له حافلة فعّالة
    var unassignedMessage: String? {
        switch assignment {
        case .primary, .substitute: nil
        case .replacedBySubstitute(_, let until): "تم تكليف سائق بديل لحافلتك حتى \(DayFormatter.displayText(for: until))"
        case .unassigned: "لا توجد حافلة مسندة لك اليوم"
        }
    }

    var isAssigned: Bool { busId != nil }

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
        return DriverStudent(id: id,
                             name: student.name,
                             grade: student.grade.map(Self.displayGrade),
                             stopName: student.stopName ?? stopNames[student.stopId],   // الاسم من /data/stops
                             isAbsentToday: isAbsent,
                             parentName: parent?.name,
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
        let urgentAlerts = urgentEvents.map(makeUrgentAlert)
        return (absenceAlerts + urgentAlerts).sorted { $0.occurredAt > $1.occurredAt }
    }

    var recentAlerts: [DriverAlert] {
        Array(alerts.prefix(Config.Display.driverHomeAlertsLimit))
    }

    var urgentAlertsCount: Int { urgentEvents.count }   // للشارة على تبويب التنبيهات
}
