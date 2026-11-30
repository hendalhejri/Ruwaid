import SwiftUI

// بطاقة تنبيه مع إجراء واحد بسيط
struct AlertCard: View {
    let alert: AttentionAlert
    var leaderCallURL: URL = ContactLinks.callLeader               // ولي الأمر يمرر رقم القائد الحقيقي؛ المدرسة تستخدم الافتراضي

    private var isImportant: Bool { alert.kind == .important }   // المهم له خلفية حمراء

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            IconCircle(
                systemName: alert.icon,
                color: alert.kind.color,
                background: isImportant ? .white : alert.kind.lightColor
            )
            VStack(alignment: .leading, spacing: 6) {
                Text(alert.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.textPrimary)
                Text(alert.detail)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                actionButton
                    .padding(.top, 4)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isImportant ? Color.dangerLight : .white, in: RoundedRectangle(cornerRadius: 18))
    }

    // الزر يفتح الشاشة المناسبة للإجراء
    @ViewBuilder
    private var actionButton: some View {
        switch alert.action {
        case .map:
            NavigationLink { MapScreen() } label: { actionLabel }
        case .contactLeader:
            NavigationLink { ContactLeaderView() } label: { actionLabel }
        case .reportAbsence:
            NavigationLink { AbsenceReportView() } label: { actionLabel }
        case .callLeader:
            Link(destination: leaderCallURL) { actionLabel }
        }
    }

    private var actionLabel: some View {
        Text(alert.actionTitle)
            .font(.caption.bold())
            .foregroundStyle(isImportant ? .white : Color.brandPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(isImportant ? Color.danger : Color.appBackground, in: Capsule())
    }
}
