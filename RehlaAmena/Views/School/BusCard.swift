import SwiftUI

// بطاقة باص
struct BusCard: View {
    let bus: Bus

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                IconCircle(systemName: "bus.fill", color: .white, background: bus.hasArrived ? .safe : .brandPrimary, size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("باص \(bus.number) · \(bus.area)")
                        .font(.subheadline.bold())
                    Text("قائد المركبة: \(bus.leader)")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                if bus.needsAttention { attentionBadge }
            }
            ProgressView(value: bus.progress)
                .tint(bus.hasArrived ? .safe : .brandPrimary)
            HStack {
                Label("\(bus.onBoard.arabic) من \(bus.total.arabic) طالب", systemImage: "person.2.fill")
                Spacer()
                Text(bus.hasArrived ? L10n.tr("وصل المدرسة") : L10n.tr("الوصول \(bus.eta)"))   // مترجم حسب لغة التطبيق
                    .foregroundStyle(bus.hasArrived ? Color.safe : Color.textSecondary)
            }
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
        }
        .foregroundStyle(Color.textPrimary)
        .cardStyle()
    }

    private var attentionBadge: some View {
        Text("يحتاج انتباه")
            .font(.caption2.bold())
            .foregroundStyle(Color.warning)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.warningLight, in: Capsule())
    }
}
