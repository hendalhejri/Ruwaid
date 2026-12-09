import SwiftUI

// الواجهة: اختيار نوع الحساب
struct WelcomeView: View {
    let onLogin: (UserRole) -> Void                    // ينادى بعد ما يكمل الدخول (ولي أمر / مدرسة)
    let onDriverLogin: (String) -> Void                // ينادى برمز السائق بعد ما يتحقق منه
    @StateObject private var viewModel = WelcomeViewModel()

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                WelcomeHeader()                        // الشعار والاسم
                rolePicker                             // اختيار الحساب
                Spacer()
                PrimaryButton(title: "متابعة", action: viewModel.continueToLogin)
                    .padding(.horizontal, 24)
                Text("بالمتابعة، أنت توافق على الشروط وسياسة الخصوصية")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                    .padding(.vertical, 16)
            }
            .background(Color.appBackground)
            .navigationDestination(isPresented: $viewModel.isShowingLogin) { loginDestination }
            .toolbarRole(.editor)                          // زر الرجوع في شاشات الدخول سهم بس (بدون Back بلغة الجوال)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { LanguageToggleButton() }   // يغيّر اللغة قبل الدخول
            }
        }
    }

    // خيارات الحساب
    private var rolePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("اختر نوع الحساب")
                .font(.title3.bold())
                .foregroundStyle(Color.textPrimary)
            RoleOption(icon: "person.fill", title: "ولي أمر", subtitle: "تابع رحلة طفلك لحظة بلحظة",
                       isSelected: viewModel.isSelected(.parent)) { viewModel.select(.parent) }
            RoleOption(icon: "graduationcap.fill", title: "المدرسة", subtitle: "تابع جميع الباصات والطلاب",
                       isSelected: viewModel.isSelected(.school)) { viewModel.select(.school) }
            RoleOption(icon: "steeringwheel", title: "سائق", subtitle: "طلاب حافلتك وتنبيهات الرحلة",
                       isSelected: viewModel.isSelected(.driver)) { viewModel.select(.driver) }
        }
        .padding(24)
    }

    // شاشة الدخول حسب الحساب المختار
    @ViewBuilder
    private var loginDestination: some View {
        switch viewModel.selectedRole {
        case .parent:
            ParentLoginView(onDone: { onLogin(.parent) })
        case .school:
            SchoolLoginView(onDone: { onLogin(.school) })
        case .driver:
            DriverLoginView(onDone: onDriverLogin)
        }
    }
}

// الشعار والاسم أعلى الترحيب
private struct WelcomeHeader: View {
    var body: some View {
        VStack(spacing: 12) {
            // شعار التطبيق الحقيقي (AppLogo) بدل أيقونة القفل، بزوايا دائرية ونفس دائرة الخلفية البيضاء
            Image("AppLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 80, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 80 * 0.22))   // زوايا دائرية ≈ ٢٢٪ من الحجم
                .background(.white, in: Circle())
                .padding(20)
                .background(.white.opacity(0.08), in: Circle())
            // اسم التطبيق الظاهر (رويد) بدل "رحلة آمنة" — من ملف الثوابت Config
            Text(WelcomeHeaderText.appName)                  // "رويد" / "Ruwaid" حسب اللغة
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
            // الوصف الجديد تحت اسم التطبيق — من ملف الثوابت Config
            Text(WelcomeHeaderText.subtitle)                 // الوصف مترجم حسب اللغة
                .foregroundStyle(.white.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .padding(.bottom, 44)
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 36, bottomTrailingRadius: 36)
                .fill(Color.brandPrimary)
                .ignoresSafeArea(edges: .top)
        }
    }
}

// خيار نوع الحساب
struct RoleOption: View {
    let icon: String
    let title: String
    let subtitle: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(isSelected ? .white : Color.brandPrimary)
                    .frame(width: 48, height: 48)
                    .background(isSelected ? Color.brandPrimary : Color.brandLight, in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 4) {
                    Text(LocalizedStringKey(title))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                        .font(.headline)
                        .foregroundStyle(Color.textPrimary)
                    Text(LocalizedStringKey(subtitle))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? Color.brandPrimary : Color.borderDefault)
            }
            .padding(18)
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .strokeBorder(isSelected ? Color.brandPrimary : Color.borderDefault, lineWidth: isSelected ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
    }
}

// المعاينة تشغّل التطبيق كامل عشان ينتقل بعد تسجيل الدخول
#Preview {
    RootView(viewModel: RootViewModel()).previewEnvironment()
}
