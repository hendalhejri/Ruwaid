import SwiftUI

// إعدادات السائق (نفس شكل إعدادات المدرسة)
struct DriverSettingsView: View {
    let onLogout: () -> Void
    @EnvironmentObject private var session: DriverSessionViewModel

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    InitialAvatar(initial: String(session.driverName.prefix(1)), size: 50, color: .white, background: .brandPrimary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.driverName).font(.headline)
                        Text(session.driverPhone)
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("عام") {
                LabeledContent("الحافلة", value: session.busNumberText)
                LabeledContent("المدرسة", value: session.schoolName)
                LanguagePickerRow()                            // "اللغة / Language": العربية أو English
                Button(role: .destructive, action: onLogout) {
                    Label("تسجيل الخروج", systemImage: "power")
                }
            }
            #if DEBUG                                          // المحاكاة تظهر في نسخة التطوير فقط
            // ===== قسم مؤقت للعرض — احذفيه لما تجهز الحساسات =====
            Section("أدوات العرض (مؤقت)") {
                NavigationLink {
                    EventSimulatorView(audience: .driver(busId: session.busId))   // خيارات الطفل حسب حافلة السائق الحالية
                } label: {
                    Label("محاكاة الأحداث", systemImage: "bell.badge")
                }
            }
            #endif
        }
        .navigationTitle("الإعدادات")
    }
}
