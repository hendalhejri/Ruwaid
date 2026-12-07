import SwiftUI

// شارة "مباشر" الخضراء (كانت مكررة في الخريطة وبطاقة الموقع)
struct LiveBadge: View {
    var body: some View {
        Label("مباشر", systemImage: "circle.fill")
            .labelStyle(StatusLabelStyle())            // نقطة + نص
            .font(.caption.bold())
            .foregroundStyle(Color.safe)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.safeLight, in: Capsule())
    }
}

// شارة "الحافلة متأخرة" — تطلع بدل شارة "مباشر" لما تتجاوز مدة الرحلة النسبة المئوية ٩٠ من بيانات Geolife
struct DelayedBadge: View {
    var body: some View {
        Label("الحافلة متأخرة", systemImage: "exclamationmark.triangle.fill")
            .labelStyle(StatusLabelStyle())
            .font(.caption.bold())
            .foregroundStyle(Color.danger)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.danger.opacity(0.15), in: Capsule())
    }
}
