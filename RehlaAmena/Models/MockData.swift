import Foundation                                      // نحتاجه للأنواع الأساسية

// بيانات تجريبية مؤقتة، تنستبدل لاحقاً ببيانات الحساسات (البطاقة، الوزن، GPS)
// ملف بيانات فقط — بدون أي منطق
enum MockData {
    // ===== هوية ولي الأمر الحالي (لين يصير فيه تسجيل دخول حقيقي) =====
    // ولي أمر حقيقي في /data/parents: أطفاله في childIds، وحافلتهم bus_1 (السائق 1001 وحافلة Wokwi)
    static let currentParentId = "parent_01"

    // مواقع تجريبية في الرياض للخريطة (كانت داخل MapScreen)
    static let homeCoordinate = Coordinate(latitude: 24.7050, longitude: 46.6700)          // المنزل
    static let fallbackBusCoordinate = Coordinate(latitude: 24.7140, longitude: 46.6790)   // الباص لو ما وصل GPS
    static let schoolCoordinate = Coordinate(latitude: 24.7240, longitude: 46.6860)        // المدرسة

    static let leaderName = "محمد العتيبي"
    static let leaderNameEn = "Mohammed Al-Otaibi"            // نفس الاسم بالإنجليزي
    static var leaderDisplayName: String { L10n.display(arabic: leaderName, english: leaderNameEn) }   // حسب اللغة
    static let leaderPhone = "0551234567"

    // طفل احتياطي (لو ما لقينا الطفل المطلوب) — بنفس لغة التطبيق عشان ما يطلع خليط
    static var child: Child {
        let name = L10n.display(arabic: "سارة أحمد", english: "Sarah Ahmed")                     // الاسم حسب اللغة
        return Child(
            id: "student_mock",
            name: name,
            initial: String(name.prefix(1)),                                                         // س / S
            grade: L10n.display(arabic: "الصف الثالث الابتدائي", english: "Grade 3 (Elementary)"),
            shortGrade: L10n.display(arabic: "الصف الثالث", english: "Grade 3"),
            school: schoolDisplayName,
            bus: L10n.display(arabic: "رقم ١٢", english: "No. 12"),
            card: L10n.display(arabic: "مفعّلة · ٤٨٢١", english: "Active · 4821"),
            pickup: L10n.display(arabic: "المنزل · ٦:٤٠ ص", english: "Home · 6:40 AM")
        )
    }

    // بيانات المدرسة
    static let schoolName = "مدرسة النور الابتدائية"
    static let schoolNameEn = "Al-Noor Primary School"         // نفس الاسم بالإنجليزي
    static var schoolDisplayName: String { L10n.display(arabic: schoolName, english: schoolNameEn) }   // حسب اللغة

}
