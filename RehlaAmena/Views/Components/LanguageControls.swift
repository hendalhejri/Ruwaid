import SwiftUI

// صف "اللغة / Language" في إعدادات ولي الأمر والسائق والمدرسة — التبديل فوري بدون إعادة تشغيل
struct LanguagePickerRow: View {
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = AppLanguage.defaultLanguage   // نفس القيمة اللي يقراها التطبيق كله

    var body: some View {
        Picker(selection: $language) {                 // تغيير القيمة = الواجهة كلها تتبدّل فورًا
            ForEach(AppLanguage.allCases) { option in
                Text(verbatim: option.nativeName)      // "العربية" / "English" بلغتها نفسها (ما تترجم)
                    .tag(option)                       // القيمة المحفوظة
            }
        } label: {
            Label {
                Text(verbatim: "اللغة / Language")     // باللغتين عشان يلقاه أي مستخدم
            } icon: {
                Image(systemName: "globe")             // نفس أيقونة صف اللغة القديم
            }
        }
    }
}

// زر صغير في شاشة الترحيب: يبدّل للغة الثانية قبل تسجيل الدخول
struct LanguageToggleButton: View {
    @AppStorage(AppLanguage.storageKey) private var language: AppLanguage = AppLanguage.defaultLanguage   // اللغة الحالية

    private var otherLanguage: AppLanguage { language == .ar ? .en : .ar }   // اللغة اللي يحوّل لها الزر

    var body: some View {
        Button {
            language = otherLanguage                   // تبديل فوري
        } label: {
            Label {
                Text(verbatim: otherLanguage.nativeName)   // "English" وهو عربي، و"العربية" وهو إنجليزي
            } icon: {
                Image(systemName: "globe")             // أيقونة اللغة
            }
            .font(.subheadline.weight(.semibold))      // زر صغير
        }
        .accessibilityLabel(Text(verbatim: "اللغة / Language"))   // لقارئ الشاشة باللغتين
    }
}
