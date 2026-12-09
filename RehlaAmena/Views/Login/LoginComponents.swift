import SwiftUI

// رأس شاشات الدخول
struct LoginHeader: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    var iconBackground: Color = .brandPrimary

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(iconColor)
                .frame(width: 72, height: 72)
                .background(iconBackground, in: RoundedRectangle(cornerRadius: 22))
            Text(LocalizedStringKey(title))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                .font(.title.bold())
                .foregroundStyle(Color.textPrimary)
            Text(LocalizedStringKey(subtitle))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.top, 20)
        .padding(.bottom, 12)
    }
}

// حقل إدخال مع عنوان
struct LoginField<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedStringKey(title))   // يترجم النص وقت الرسم (العربي مفتاح الكتالوج؛ النص المترجم من قبل يمر كما هو)
                .font(.subheadline.bold())
                .foregroundStyle(Color.textPrimary)             // لون ثابت: ما يصير أبيض في الوضع الداكن
            content
                .inputTextStyle()                               // نص الحقل بألوان التطبيق
                .padding(16)
                .background(.white, in: RoundedRectangle(cornerRadius: 16))
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.borderDefault) }
                .environment(\.layoutDirection, .leftToRight)   // الإيميل والرموز من اليسار
        }
    }
}

// ألوان نص الحقول: خلفياتها بيضاء ثابتة، فلازم النص يكون بلون ثابت غامق مو لون النظام
extension View {
    func inputTextStyle() -> some View {
        self
            .foregroundStyle(Color.textPrimary)                 // النص المكتوب
            .tint(Color.brandPrimary)                           // المؤشر والتحديد
    }

    // إطار الحقول المهمة (الجوال والرمز) — كان مكرر في شاشتين
    func highlightedFieldStyle() -> some View {
        self
            .inputTextStyle()                                   // نفس ألوان باقي الحقول
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.brandPrimary, lineWidth: 1.5) }
            .environment(\.layoutDirection, .leftToRight)       // الأرقام من اليسار لليمين
    }
}
