import Foundation                                      // Date و Calendar
import Combine                                         // ObservableObject و @Published

// سجل الرحلات — الأيام والملخص يُبنون من بيانات FamilyViewModel الحقيقية (مرور /checkpoints وبلاغات /absences)
// بدل MockData.history الثابتة، لأول طفل لولي الأمر (نفس افتراض بقية الشاشات مثل quickMessages وleaderName)
@MainActor
final class HistoryViewModel: ObservableObject {
    // عدد الأيام المعروضة لكل فترة — تحديد الفترة فعليًا يغيّر عدد الأيام المحسوبة (مو بس اسمها)
    enum Period: CaseIterable {
        case week, month
        var daysCount: Int { self == .week ? 7 : 30 }
    }

    @Published var selectedPeriod: Period = .week      // هذا الأسبوع افتراضيًا

    // ملخص الفترة المختارة: رحلات مكتملة، أيام غياب، تنبيهات — لأول طفل لولي الأمر
    func summary(for family: FamilyViewModel) -> HistorySummary {
        guard family.childCards.first != nil else { return HistorySummary(completedTrips: 0.arabic, absences: 0.arabic, alerts: 0.arabic) }   // ٠ بالعربي، 0 بالإنجليزي
        let trips = days(for: family).flatMap(\.trips)
        let completed = trips.filter { $0.status == .done }.count              // "الذهاب"/"العودة" اللي اكتملت فعليًا
        let absentDays = trips.filter { $0.status == .absent }.count           // أيام الغياب داخل الفترة
        return HistorySummary(completedTrips: completed.arabic, absences: absentDays.arabic, alerts: alertsCount(for: family).arabic)
    }

    // أيام الفترة المختارة، الأحدث أول — لأول طفل لولي الأمر
    func days(for family: FamilyViewModel) -> [HistoryDay] {
        guard let child = family.childCards.first else { return [] }
        return (0..<selectedPeriod.daysCount).map { dayCard(childId: child.id, dayOffset: -$0, family: family) }
    }

    // MARK: - بناء يوم وحدة

    private func dayCard(childId: String, dayOffset: Int, family: FamilyViewModel) -> HistoryDay {
        let day = DayFormatter.string(daysFromToday: dayOffset)
        let title = dayOffset == 0 ? L10n.tr("اليوم، \(DayFormatter.displayText(for: day))") : DayFormatter.displayText(for: day)   // مترجم حسب لغة التطبيق
        if family.absences.contains(where: { $0.record.studentId == childId && $0.record.date == day }) {
            return HistoryDay(title: title, trips: [HistoryTrip(label: L10n.tr("اليوم كامل"), value: L10n.tr("غياب، تم إبلاغ المدرسة"), status: .absent)])   // مترجم حسب لغة التطبيق
        }
        let timeline = StudentLocationResolver().timeline(of: childId, passes: family.passes, day: day)
        return HistoryDay(title: title, trips: [morningTrip(timeline), returnTrip(timeline)])
    }

    // "الذهاب": وقت الركوب ← وقت الوصول للمدرسة، أو "لم تبدأ بعد" لو ما ركب ذاك اليوم
    private func morningTrip(_ timeline: LocationTimeline) -> HistoryTrip {
        guard let boarded = timeline.transitions.first(where: { $0.to == .onBus }) else {
            return HistoryTrip(label: L10n.tr("الذهاب"), value: L10n.tr("لم تبدأ بعد"), status: .pending)   // مترجم حسب لغة التطبيق
        }
        let arrived = timeline.transitions.first { $0.to == .atSchool }
        let value = L10n.tr("\(time(boarded.timestamp)) ← \(arrived.map { time($0.timestamp) } ?? L10n.tr("لم يصل بعد"))")   // السهم يتبع الاتجاه: ← بالعربي، → بالإنجليزي
        return HistoryTrip(label: L10n.tr("الذهاب"), value: value, status: arrived != nil ? .done : .pending)   // مترجم حسب لغة التطبيق
    }

    // "العودة": وقت الخروج من المدرسة ← وقت الوصول للبيت، أو "لم تبدأ بعد" لو ما طلع من المدرسة ذاك اليوم
    private func returnTrip(_ timeline: LocationTimeline) -> HistoryTrip {
        guard let left = timeline.transitions.first(where: { $0.to == .offSchool }) else {
            return HistoryTrip(label: L10n.tr("العودة"), value: L10n.tr("لم تبدأ بعد"), status: .pending)   // مترجم حسب لغة التطبيق
        }
        let home = timeline.transitions.first { $0.to == .home }
        let value = L10n.tr("\(time(left.timestamp)) ← \(home.map { time($0.timestamp) } ?? L10n.tr("لم يصل بعد"))")   // السهم يتبع الاتجاه: ← بالعربي، → بالإنجليزي
        return HistoryTrip(label: L10n.tr("العودة"), value: value, status: home != nil ? .done : .pending)   // مترجم حسب لغة التطبيق
    }

    private func time(_ milliseconds: Double) -> String { Date(millisecondsSince1970: milliseconds).arabicShortTime }

    // تنبيهات أول طفل العاجلة (نزل وما دخل، تصعيد...) داخل أيام الفترة المختارة
    private func alertsCount(for family: FamilyViewModel) -> Int {
        guard let childId = family.childCards.first?.id else { return 0 }
        let daysInRange = Set((0..<selectedPeriod.daysCount).map { DayFormatter.string(daysFromToday: -$0) })
        return family.events.filter {
            $0.record.studentId == childId && $0.record.type.isUrgent
                && daysInRange.contains(DayFormatter.string(from: Date(millisecondsSince1970: $0.record.timestamp)))
        }.count
    }
}
