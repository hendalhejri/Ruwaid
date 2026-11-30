import SwiftUI

// قائد المركبة مع زر الرسالة والاتصال
struct LeaderRow: View {
    var body: some View {
        HStack(spacing: 12) {
            InitialAvatar(initial: "م")
            VStack(alignment: .leading, spacing: 3) {
                Text(MockData.leaderName)
                    .font(.subheadline.bold())
                Text("قائد المركبة · باص ١٢")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            NavigationLink {
                ContactLeaderView()                    // شاشة الرسائل
            } label: {
                IconCircle(systemName: "message.fill", color: .brandPrimary, background: .brandLight, size: 44)
            }
            Link(destination: ContactLinks.callLeader) {   // اتصال مباشر
                IconCircle(systemName: "phone.fill", color: .white, background: .safe, size: 44)
            }
        }
    }
}
