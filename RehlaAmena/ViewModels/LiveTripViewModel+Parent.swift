import Foundation                                      // الأنواع الأساسية

// كل اللي تعرضه شاشات ولي الأمر يتحسب هنا من قراءات الحساسات — الـ Views تعرض بس
extension LiveTripViewModel {

    // MARK: - الحالة

    // حالة الطالب الحالية (الأولوية: غياب ← وصول ← جلوس ← ركوب)
    var studentStatus: StudentStatus {
        if trip.absent == true { return .absent }
        if trip.arrived { return .arrived }
        if trip.seated { return .seated }
        if trip.boarded { return .boarded }
        return .notBoarded
    }

    // خطوات الرحلة الثلاث في بطاقة الطالب
    var tripSteps: [TripStepInfo] {
        [
            TripStepInfo(number: 1, title: "ركوب الباص",
                         time: trip.boardedAt.map { "\($0) · بالبطاقة" } ?? "بانتظار البطاقة",   // الوقت أو حالة الانتظار
                         isDone: trip.boarded || trip.arrived),                                   // لو وصل فأكيد ركب
            TripStepInfo(number: 2, title: "تأكيد الجلوس",
                         time: trip.seatedAt.map { "\($0) · حساس الوزن" } ?? "بانتظار الحساس",
                         isDone: trip.seated || trip.arrived),
            TripStepInfo(number: 3, title: "الوصول للمدرسة",
                         time: trip.arrivedAt ?? "متوقع ٧:١٥ ص",
                         isDone: trip.arrived)
        ]
    }

    // MARK: - النشاطات

    // نشاطات اليوم، الأحدث أول
    var todayEvents: [TripEvent] {
        let events = [boardedEvent, seatedEvent, arrivedEvent].compactMap { $0 }   // نشيل اللي ما صار
        return events.reversed()                                                   // الأحدث فوق
    }

    // آخر نشاطات للرئيسية
    var recentEvents: [TripEvent] {
        Array(todayEvents.prefix(Config.Display.homeRecentEventsLimit))
    }

    private var boardedEvent: TripEvent? {
        trip.boardedAt.map { TripEvent(icon: "creditcard", title: "ركبت \(childFirstName) الباص", detail: "مرّرت بطاقتها عند الباب", time: $0, kind: .info) }
    }

    private var seatedEvent: TripEvent? {
        trip.seatedAt.map { TripEvent(icon: "checkmark", title: "\(childFirstName) في مقعدها", detail: "تأكدنا من جلوسها", time: $0, kind: .safe) }
    }

    private var arrivedEvent: TripEvent? {
        trip.arrivedAt.map { TripEvent(icon: "graduationcap", title: "وصلت \(childFirstName) المدرسة", detail: "وصلت بسلام", time: $0, kind: .safe) }
    }

    // الاسم الأول للطفل (كان يتكرر في أكثر من مكان)
    var childFirstName: String {
        MockData.child.name.components(separatedBy: " ").first ?? ""
    }

    // MARK: - التنبيهات

    // تنبيهات ولي الأمر: تجريبية بدون Firebase، أو من كود الحساس
    var parentAlerts: [AttentionAlert] {
        guard Config.Firebase.isConfigured else { return MockData.alerts }
        return sensorAlert.map { [$0] } ?? []          // تنبيه واحد أو ولا شي
    }

    // هل فيه تنبيه؟ (للنقطة الحمراء على الجرس)
    var hasParentAlerts: Bool { !parentAlerts.isEmpty }

    // التنبيه اللي يظهر في الرئيسية (فقط لما Firebase مضبوط)
    var homeAlert: AttentionAlert? {
        Config.Firebase.isConfigured ? parentAlerts.first : nil
    }

    // تنبيهات قسم "اليوم" في شاشة التنبيهات
    var todayAlerts: [AttentionAlert] {
        Array(parentAlerts.prefix(Config.Display.notificationsTodayAlertsLimit))
    }

    // يحوّل كود الحساس لتنبيه مفهوم
    private var sensorAlert: AttentionAlert? {
        switch trip.alert.flatMap(SensorAlertCode.init(rawValue:)) {
        case .seatNotConfirmed:
            AttentionAlert(icon: "person.fill", title: "لم نتأكد من جلوس \(childFirstName) بعد", detail: "أرسلنا تنبيهاً لقائد المركبة للتأكد", actionTitle: "تواصل مع قائد المركبة", action: .contactLeader, kind: .warning)
        case .seatOccupiedAfterTrip:
            AttentionAlert(icon: "phone.fill", title: "يرجى التحقق من الباص", detail: "رُصد وجود على المقعد بعد نهاية الرحلة، وأبلغنا قائد المركبة والمدرسة", actionTitle: "اتصل بقائد المركبة", action: .callLeader, kind: .important)
        case nil:
            nil                                        // ما فيه تنبيه أو كود غير معروف
        }
    }

    // MARK: - الخريطة

    // موقع الباص من GPS، ولو ما وصلت قراءة نستخدم موقع تجريبي
    var busCoordinate: Coordinate {
        guard let latitude = trip.lat, let longitude = trip.lng else { return MockData.fallbackBusCoordinate }
        return Coordinate(latitude: latitude, longitude: longitude)
    }
}
