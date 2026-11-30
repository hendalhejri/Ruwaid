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
