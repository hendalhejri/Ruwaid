import Foundation                                      // Date

// تنبيهات السائق: بلاغات الغياب + "طفل داخل الحافلة"
extension DriverSessionViewModel {

    // MARK: - الغياب

    // يحدّث بلاغات الحافلة، ويطلّع تنبيه لكل بلاغ جديد
    func refreshAbsences() async {
        guard let busId else { return }
        do {
            let update = try await absenceRegistry.fetchAbsenceUpdate(forBus: busId)   // الفلترة بالحافلة داخل الخدمة
            busAbsences = update.recent.filter { isWithinAssignment(Date(millisecondsSince1970: $0.record.createdAt)) }
            for absence in update.new where isWithinAssignment(Date(millisecondsSince1970: absence.record.createdAt)) {
                await notifyAbsence(absence)
            }
        } catch {
            errorLogger.log(error, context: "قراءة الغياب")
        }
    }

    private func notifyAbsence(_ absence: IdentifiedAbsence) async {
        guard let alert = makeAbsenceAlert(from: absence) else { return }   // طالب مو في حافلتي
        await deliver(alert, isUrgent: false)
    }

    // MARK: - طفل داخل الحافلة

    // يحدّث أحداث "طفل داخل الحافلة" لحافلتي، ويفتح الشاشة الحمراء لكل حدث جديد
    func refreshUrgentEvents() async {
        do {
            let update = try await eventFeed.fetchEventUpdate()            // نفس FirebaseEventService حق ولي الأمر
            urgentEvents = update.recent.filter(isUrgentForMyBus)
            for event in update.new.filter(isUrgentForMyBus) { await notifyUrgent(event) }
        } catch {
            errorLogger.log(error, context: "قراءة الأحداث")
        }
    }

    // الحدث "طفل داخل الحافلة" ويخص حافلتي (من busId، ولو ناقص من قائمة طلابي) وداخل فترة تكليفي
    private func isUrgentForMyBus(_ event: IdentifiedTripEvent) -> Bool {
        guard event.record.type == .childLeftOnBus,
              isWithinAssignment(Date(millisecondsSince1970: event.record.timestamp)) else { return false }
        if let eventBusId = event.record.busId { return eventBusId == busId }
        return roster[event.record.studentId] != nil
    }

    private func notifyUrgent(_ event: IdentifiedTripEvent) async {
        let alert = makeUrgentAlert(from: event)
        activeUrgentAlert = alert                      // الشاشة الحمراء تطلع فورًا
        await deliver(alert, isUrgent: true)           // + تنبيه .timeSensitive
    }

    // البديل يشوف تنبيهات الحافلة من بداية تكليفه فقط، مو تاريخ السائق الأساسي قبله
    private func isWithinAssignment(_ date: Date) -> Bool {
        guard case .substitute(_, let from, _) = assignment else { return true }   // الأساسي يشوف سجل حافلته كامل
        return DayFormatter.string(from: date) >= from
    }

    // MARK: - بناء التنبيهات

    func makeAbsenceAlert(from absence: IdentifiedAbsence) -> DriverAlert? {
        guard let student = roster[absence.record.studentId] else { return nil }   // طالب حافلتي فقط
        return DriverAlert(id: absence.id,
                           kind: .absence,
                           studentName: student.name,
                           occurredAt: Date(millisecondsSince1970: absence.record.createdAt),
                           absenceDate: absence.record.date)
    }

    func makeUrgentAlert(from event: IdentifiedTripEvent) -> DriverAlert {
        DriverAlert(id: event.id,
                    kind: .childLeftOnBus,
                    studentName: roster[event.record.studentId]?.name ?? DriverAlertText.unknownStudentName,
                    occurredAt: Date(millisecondsSince1970: event.record.timestamp),
                    absenceDate: nil)
    }

    // نفس NotificationService حق ولي الأمر
    private func deliver(_ alert: DriverAlert, isUrgent: Bool) async {
        let notification = AppNotification(id: alert.id,
                                           title: Config.Notifications.title,
                                           body: alert.message,
                                           isUrgent: isUrgent)
        do {
            try await notifier.send(notification)
        } catch {
            errorLogger.log(error, context: "تنبيه السائق \(alert.id)")
        }
    }
}

extension Date {
    // Firebase يحفظ الوقت بالملي ثانية، و Date يتعامل بالثواني
    init(millisecondsSince1970 milliseconds: Double) {
        self.init(timeIntervalSince1970: milliseconds / Config.Units.millisecondsPerSecond)
    }
}
