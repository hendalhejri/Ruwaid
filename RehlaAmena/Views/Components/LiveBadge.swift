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
