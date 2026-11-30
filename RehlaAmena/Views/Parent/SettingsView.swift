import SwiftUI

// إعدادات ولي الأمر
struct SettingsView: View {
    let onLogout: () -> Void
    @StateObject private var viewModel = SettingsViewModel()

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    InitialAvatar(initial: "أ", size: 50, color: .white, background: .brandPrimary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(MockData.parentName)
                            .font(.headline)
                        Text(MockData.parentPhone)
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("أطفالي") {
                NavigationLink {
                    ChildProfileView()
                } label: {
                    Label("\(MockData.child.name) · الصف الثالث", systemImage: "person.fill")
                }
                Label("إضافة طفل", systemImage: "plus")
                    .foregroundStyle(Color.brandPrimary)
            }
            Section("التنبيهات") {
                Toggle(isOn: $viewModel.tripAlertsEnabled) { Label("تنبيهات الرحلة", systemImage: "bus") }
                Toggle(isOn: $viewModel.delayAlertsEnabled) { Label("تنبيهات التأخير", systemImage: "timer") }
                Toggle(isOn: $viewModel.soundEnabled) { Label("صوت التنبيهات", systemImage: "speaker.wave.2.fill") }
            }
            .tint(.safe)
            Section("عام") {
                LabeledContent {
                    Text("العربية")
                } label: {
                    Label("اللغة", systemImage: "globe")
                }
                Label("المساعدة والدعم", systemImage: "questionmark.circle")
                Button(role: .destructive, action: onLogout) {
                    Label("تسجيل الخروج", systemImage: "power")
                }
            }

            #if DEBUG                                          // المحاكاة تظهر في نسخة التطوير فقط
            // ===== قسم مؤقت للعرض — احذفيه لما تجهز الحساسات =====
            Section("أدوات العرض (مؤقت)") {
                NavigationLink {
                    EventSimulatorView(audience: .parent)      // يكتب أحداث في /events فيطلع التنبيه
                } label: {
                    Label("محاكاة الأحداث", systemImage: "bell.badge")
                }
            }
            #endif
        }
        .navigationTitle("الإعدادات")
    }
}

#Preview {
    NavigationStack { SettingsView(onLogout: {}) }.previewEnvironment()
}
