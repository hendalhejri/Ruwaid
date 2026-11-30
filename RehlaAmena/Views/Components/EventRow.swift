import SwiftUI

// صف نشاط
struct EventRow: View {
    let event: TripEvent

    var body: some View {
        HStack(spacing: 12) {
            IconCircle(systemName: event.icon, color: event.kind.color, background: event.kind.lightColor)
            VStack(alignment: .leading, spacing: 3) {
                Text(event.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(Color.textPrimary)
                Text(event.detail)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            Text(event.time)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .cardStyle(padding: 14)
    }
}
