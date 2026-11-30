import Foundation                                      // URL

// روابط الاتصال بقائد المركبة (كانت مكررة في ٤ أماكن)
enum ContactLinks {
    // رابط اتصال؛ الرقم ثابت ومضمون فالـ ! آمن هنا
    static var callLeader: URL { URL(string: Config.Contact.phoneCallScheme + MockData.leaderPhone)! }
    // رابط رسالة SMS
    static var messageLeader: URL { URL(string: Config.Contact.smsScheme + MockData.leaderPhone)! }

    // رابط اتصال بأي رقم (ولي أمر من شاشة السائق)؛ nil لو الرقم ما يصلح كرابط
    static func call(_ phone: String) -> URL? {
        let digits = phone.filter { $0.isNumber || $0 == "+" }   // نشيل المسافات والشرطات
        return URL(string: Config.Contact.phoneCallScheme + digits)
    }
}
