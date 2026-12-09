import SwiftUI

// صف طالب مع مكانه الحالي وبيانات ولي أمره
struct StudentRow: View {
    let student: Student

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                InitialAvatar(initial: String(student.name.prefix(1)), size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text(student.name)
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.textPrimary)
                    Text("الصف \(student.grade) · باص \(student.bus)")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                Text(student.statusTitle)
                    .font(.caption2.bold())
                    .foregroundStyle(student.statusKind.color)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(student.statusKind.lightColor, in: Capsule())
            }
            Divider()                                                         // فاصل قبل بيانات ولي الأمر (نفس شكل صف السائق)
            ParentContactRow(name: student.parentName, phone: student.parentPhone)   // اسم وجوال ولي الأمر مع زر اتصال — تحتاجه المدرسة عند الغياب أو الطوارئ
        }
        .cardStyle(padding: 12)
    }
}

// ولي الأمر ورقمه وزر الاتصال (نفس ParentContactRow في DriverStudentRow، لكن لشاشات المدرسة)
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
