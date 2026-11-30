import SwiftUI

// صف طالب مع مكانه الحالي
struct StudentRow: View {
    let student: Student

    var body: some View {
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
        .cardStyle(padding: 12)
    }
}
