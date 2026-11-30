import Foundation                                      // URL

// روابط الاتصال بقائد المركبة (كانت مكررة في ٤ أماكن)
enum ContactLinks {
    // رابط اتصال؛ الرقم ثابت ومضمون فالـ ! آمن هنا
    static var callLeader: URL { URL(string: Config.Contact.phoneCallScheme + MockData.leaderPhone)! }
    // رابط رسالة SMS
    static var messageLeader: URL { URL(string: Config.Contact.smsScheme + MockData.leaderPhone)! }

    // رابط اتصال بأي رقم (ولي أمر من شاشة السائق، أو قائد المركبة)؛ nil لو الرقم ما يصلح كرابط
    static func call(_ phone: String) -> URL? {
        URL(string: Config.Contact.phoneCallScheme + digitsOnly(phone))
    }

    // رابط رسالة SMS لأي رقم
    static func message(_ phone: String) -> URL? {
        URL(string: Config.Contact.smsScheme + digitsOnly(phone))
    }

    private static func digitsOnly(_ phone: String) -> String {
        phone.filter { $0.isNumber || $0 == "+" }      // نشيل المسافات والشرطات
    }
}
