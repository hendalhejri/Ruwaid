import SwiftUI

// إعدادات المدرسة
struct SchoolSettingsView: View {
    let onLogout: () -> Void
    @EnvironmentObject private var session: LiveTripViewModel

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    IconCircle(systemName: "graduationcap.fill", color: .white, background: .brandPrimary, size: 50)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(MockData.schoolName).font(.headline)
                        Text("رمز المدرسة: RYD-1024")
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("عام") {
                LabeledContent("عدد الباصات", value: session.busCount.arabic)
                LabeledContent("عدد الطلاب", value: session.totalStudentsCount.arabic)
                Label("المساعدة والدعم", systemImage: "questionmark.circle")
                Button(role: .destructive, action: onLogout) {
                    Label("تسجيل الخروج", systemImage: "power")
                }
            }
        }
        .navigationTitle("الإعدادات")
    }
}

#Preview {
    NavigationStack { SchoolSettingsView(onLogout: {}) }.previewEnvironment()
}
