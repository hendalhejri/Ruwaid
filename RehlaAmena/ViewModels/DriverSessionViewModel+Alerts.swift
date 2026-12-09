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

    // MARK: - المرور (مكان كل طالب)

    func refreshPasses() async {
        do {
            passes = try await checkpointLog.fetchRecentPasses().filter { roster[$0.record.studentId] != nil }   // طلاب حافلتي فقط
        } catch {
            errorLogger.log(error, context: "مرور طلاب الحافلة")
        }
    }

    // MARK: - طفل منسي + قراءة غير متوقعة

    // يحدّث تنبيهات حافلتي، ويكتب التصعيد لو حان وقته، ويفتح الشاشة الحمراء لكل طفل منسي ما انحل
    func refreshBusEvents() async {
        do {
            let update = try await eventFeed.fetchEventUpdate()            // نفس FirebaseEventService حق ولي الأمر
            let mine = update.recent.filter { isForMyBus($0) }
            busEvents = mine.filter { Self.driverTypes.contains($0.record.type) }
            try await alertWriter.writeDueAlerts(passes: passes, events: mine, studentIds: [], studentBus: [:], now: Date())   // التصعيد
            for event in update.new.filter({ isForMyBus($0) && Self.driverTypes.contains($0.record.type) }) { await notify(event) }
            presentUnresolvedChildLeftOnBus()
        } catch {
            errorLogger.log(error, context: "قراءة الأحداث")
        }
    }

    private static let driverTypes: Set<TripEventType> = [.childLeftOnBus, .anomaly]   // اللي audience حقها فيه السائق

    // الحدث يخص حافلتي (من busId، ولو ناقص من قائمة طلابي) وداخل فترة تكليفي
    private func isForMyBus(_ event: IdentifiedTripEvent) -> Bool {
        guard isWithinAssignment(Date(millisecondsSince1970: event.record.timestamp)) else { return false }
        if let eventBusId = event.record.busId { return eventBusId == busId }
        return roster[event.record.studentId] != nil
    }

    private func notify(_ event: IdentifiedTripEvent) async {
        let alert = makeBusAlert(from: event)
        await deliver(alert, isUrgent: event.record.type == .childLeftOnBus)   // الطفل المنسي .timeSensitive
    }

    // طفل منسي ما ضغط عليه "تحققت" → الشاشة الحمراء تبقى (حتى لو فتح التطبيق بعدين)
    private func presentUnresolvedChildLeftOnBus() {
        guard activeUrgentAlert == nil,
              let pending = busEvents.last(where: { $0.record.type == .childLeftOnBus && $0.record.resolvedAt == nil }) else { return }
        activeUrgentAlert = makeBusAlert(from: pending)
    }

    // MARK: - "إنهاء الرحلة"

    func requestEndTrip() { isConfirmingEndTrip = true }   // التأكيد أول

    // يفحص الحافلة: طالب onBus أو وزن → childLeftOnBus، ثم دورة فورية عشان الشاشة الحمراء تطلع مباشرة
    func endTrip() {
        guard let busId else { return }
        Task {
            isEndingTrip = true
            defer { isEndingTrip = false }
            do {
                let reported = try await tripEnder.endTrip(busId: busId)
                endTripMessage = reported.isEmpty ? L10n.tr("الحافلة فاضية — ما فيه أحد منسي") : nil   // لو فيه منسي الشاشة الحمراء تكفي
                await refresh()
            } catch {
                endTripMessage = error.localizedDescription
            }
        }
    }

    // MARK: - "تحققت من الحافلة"

    // لو حساس المقاعد للحين يقيس وزن → ما نقفل التنبيه
    func verifyBusChecked() {
        guard let alert = activeUrgentAlert, let busId else { return }
        Task {
            isVerifying = true
            defer { isVerifying = false }
            do {
                let weight = try await busStates.state(ofBus: busId)?.seatWeightKg ?? 0
                guard weight < Config.Seats.occupiedThresholdKg else {
                    verificationMessage = L10n.tr("حساس المقاعد للحين يقيس \(Int(weight)) كجم — تحقق من المقاعد مرة ثانية")   // مترجم حسب لغة التطبيق
                    return
                }
                try await eventPublisher.resolve(eventId: alert.id)           // السائق تحقق → ما فيه تصعيد
                markResolvedLocally(alert.id)
                verificationMessage = nil
                activeUrgentAlert = nil
            } catch {
                verificationMessage = error.localizedDescription
            }
        }
    }

    // نحدّث النسخة المحلية فورًا عشان ما ترجع الشاشة الحمراء قبل القراءة الجاية
    private func markResolvedLocally(_ eventId: String) {
        busEvents = busEvents.map { event in
            guard event.id == eventId else { return event }
            var record = event.record
            record.resolvedAt = Date().timeIntervalSince1970 * Config.Units.millisecondsPerSecond
            return IdentifiedTripEvent(id: event.id, record: record)
        }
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
                           studentName: student.displayName,   // الاسم/اللوحة حسب اللغة
                           occurredAt: Date(millisecondsSince1970: absence.record.createdAt),
                           absenceDate: absence.record.date,
                           isFemale: student.isFemale)
    }

    func makeBusAlert(from event: IdentifiedTripEvent) -> DriverAlert {
        let student = roster[event.record.studentId]                              // nil لو حساس الوزن بدون هوية معروفة
        return DriverAlert(id: event.id,
                    kind: event.record.type == .anomaly ? .anomaly : .childLeftOnBus,
                    studentName: student?.displayName ?? DriverAlertText.unknownStudentName,
                    occurredAt: Date(millisecondsSince1970: event.record.timestamp),
                    absenceDate: nil,
                    checkpoint: event.record.checkpoint,
                    isFemale: student?.isFemale ?? false)                          // عشان "ما زالت" تظهر للبنت في الشاشة الحمراء
    }

    // نفس NotificationService حق ولي الأمر
    private func deliver(_ alert: DriverAlert, isUrgent: Bool) async {
        let notification = AppNotification(id: alert.id,
                                           title: L10n.tr(key: Config.Notifications.title),   // مترجم حسب لغة التطبيق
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
