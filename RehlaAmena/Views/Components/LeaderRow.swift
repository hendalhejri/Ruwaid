import SwiftUI

// قائد المركبة مع زر الرسالة والاتصال
struct LeaderRow: View {
    @EnvironmentObject private var family: FamilyViewModel      // قائد مركبة الطفل اليوم (أساسي أو بديل)

    var body: some View {
        HStack(spacing: 12) {
            InitialAvatar(initial: family.leaderInitial)
            VStack(alignment: .leading, spacing: 3) {
                Text(family.leaderName)
                    .font(.subheadline.bold())
                Text(family.leaderSubtitle)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer()
            NavigationLink {
                ContactLeaderView()                    // شاشة الرسائل
            } label: {
                IconCircle(systemName: "message.fill", color: .brandPrimary, background: .brandLight, size: 44)
            }
            Link(destination: family.leaderCallURL) {   // اتصال مباشر
                IconCircle(systemName: "phone.fill", color: .white, background: .safe, size: 44)
            }
        }
    }
}
