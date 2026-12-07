import Foundation                                      // UnicodeScalar

// يحوّل كل رقم عربي (٠-٩) أو فارسي (۰-۹) داخل النص إلى رقمه الإنجليزي المقابل؛ باقي الأحرف تبقى كما هي
// نستخدمها في كل خانة دخول فيها أرقام (رمز السائق، رقم الجوال، رمز التحقق) قبل أي مقارنة أو استخدام
extension String {
    var normalizedDigits: String {
        String(map { character -> Character in
            guard let scalar = character.unicodeScalars.first, character.unicodeScalars.count == 1 else { return character }
            switch scalar.value {
            case 0x0660...0x0669: return Character(UnicodeScalar(scalar.value - 0x0660 + 48)!)   // عربي ٠-٩ → 0-9
            case 0x06F0...0x06F9: return Character(UnicodeScalar(scalar.value - 0x06F0 + 48)!)   // فارسي ۰-۹ → 0-9
            default: return character
            }
        })
    }
}
