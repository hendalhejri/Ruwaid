import SwiftUI

// إعدادات ولي الأمر
struct SettingsView: View {
    let onLogout: () -> Void
    @StateObject private var viewModel = SettingsViewModel()
    @EnvironmentObject private var family: FamilyViewModel      // ولي الأمر وأطفاله الحقيقيين

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    InitialAvatar(initial: String(family.parentName.prefix(1)), size: 50, color: .white, background: .brandPrimary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(family.parentName)
                            .font(.headline)
                        Text(family.parentPhone)
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Section("أطفالي") {
                ForEach(family.childCards) { child in                  // صف لكل طفل
                    NavigationLink {
                        ChildProfileView(childId: child.id)
                    } label: {
                        Label("\(child.name) · \(child.shortGrade)", systemImage: "person.fill")
                    }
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
                NavigationLink {
                    TripReplayView()                           // يعيد مسار GPS حقيقي (الرياض افتراضيًا، أو GeoLife) ويكتبه في /trip
                } label: {
                    Label("إعادة رحلة حقيقية", systemImage: "location.fill")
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
