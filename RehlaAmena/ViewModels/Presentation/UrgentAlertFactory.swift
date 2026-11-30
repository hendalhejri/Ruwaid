import Foundation                                      // components(separatedBy:)

// يبني بطاقة "يحتاج انتباهك" من حدث childLeftOnBus حقيقي — مشترك بين ولي الأمر والمدرسة
// (كانت التنبيهات تجي من /trip بدون studentId فتستخدم اسم تجريبي)
enum UrgentAlertFactory {

    // ولي الأمر: باسم طفله الأول وبتصريف جنسه
    static func parentAlert(child: StudentProfile) -> AttentionAlert {
        let firstName = child.name.components(separatedBy: " ").first ?? child.name
        let words = GenderedWords(isFemale: child.isFemale)
        return AttentionAlert(icon: "phone.fill",
                              title: "\(firstName) \(words.stillOnBus) داخل الحافلة",
                              detail: "رُصد بعد نهاية الرحلة، وأبلغنا قائد المركبة والمدرسة",
                              actionTitle: "اتصل بقائد المركبة",
                              action: .callLeader,
                              kind: .important)
    }

    // المدرسة: الاسم الكامل والحافلة
    static func schoolAlert(student: StudentProfile, busLabel: String) -> AttentionAlert {
        let words = GenderedWords(isFemale: student.isFemale)
        return AttentionAlert(icon: "phone.fill",
                              title: "\(student.name): \(words.stillOnBus) داخل الحافلة",
                              detail: "حافلة \(busLabel) · أبلغنا ولي الأمر وقائد المركبة",
                              actionTitle: "اتصل بقائد المركبة",
                              action: .callLeader,
                              kind: .important)
    }
}
