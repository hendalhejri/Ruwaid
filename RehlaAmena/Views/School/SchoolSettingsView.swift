import SwiftUI

// إعدادات المدرسة
struct SchoolSettingsView: View {
    let onLogout: () -> Void
    @EnvironmentObject private var dashboard: SchoolDashboardViewModel

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    IconCircle(systemName: "graduationcap.fill", color: .white, background: .brandPrimary, size: 50)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(MockData.schoolDisplayName).font(.headline)   // اسم المدرسة حسب اللغة
                        Text("رمز المدرسة: RYD-1024")
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("عام") {
                LabeledContent("عدد الباصات", value: dashboard.busCount.arabic)
                LabeledContent("عدد الطلاب", value: dashboard.totalStudentsCount.arabic)
                LanguagePickerRow()                            // "اللغة / Language": العربية أو English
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
