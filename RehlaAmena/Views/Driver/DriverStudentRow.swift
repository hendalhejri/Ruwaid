import SwiftUI

// صف طالب عند السائق: بياناته وحالته اليوم وولي أمره مع زر اتصال
struct DriverStudentRow: View {
    let student: DriverStudent

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                InitialAvatar(initial: String(student.name.prefix(1)), size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(student.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.textPrimary)
                    Text(studentDetails)
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                LocationBadge(title: student.locationTitle, kind: student.locationKind)   // مكانه الحالي (أو غائب)
            }
            Divider()
            ParentContactRow(name: student.parentName, phone: student.parentPhone)
        }
        .cardStyle(padding: 12)
        .opacity(student.isAbsentToday ? 0.75 : 1)    // الغائب باهت شوي عشان يبان من أول نظرة
    }

    // "الصف الثالث · حي الملقا · المنزل"
    private var studentDetails: String {
        [student.grade.map { L10n.tr("الصف \($0)") }, student.stopName]   // مترجم حسب لغة التطبيق
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

// شارة مكان الطالب (نفس شارة حالة الطالب عند المدرسة)
private struct LocationBadge: View {
    let title: String
    let kind: EventKind

    var body: some View {
        Text(title)
            .font(.caption2.bold())
            .foregroundStyle(kind.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(kind.lightColor, in: Capsule())
    }
}

// ولي الأمر ورقمه وزر الاتصال
private struct ParentContactRow: View {
    let name: String?
    let phone: String?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "person.fill")
                .font(.caption)
                .foregroundStyle(Color.brandPrimary)
            VStack(alignment: .leading, spacing: 2) {
                Text(name ?? L10n.tr("ولي الأمر"))   // الاسم من Firebase كما هو، والبديل مترجم
                    .font(.caption.bold())
                    .foregroundStyle(Color.textPrimary)
                Text(phone ?? L10n.tr("لا يوجد رقم"))   // الرقم كما هو، والبديل مترجم
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .environment(\.layoutDirection, .leftToRight)   // الرقم من اليسار لليمين
            }
            Spacer()
            if let phone, let url = ContactLinks.call(phone) {   // الزر يظهر بس لو فيه رقم صالح
                Link(destination: url) {
                    IconCircle(systemName: "phone.fill", color: .white, background: .safe, size: 36)
                }
            }
        }
    }
}
