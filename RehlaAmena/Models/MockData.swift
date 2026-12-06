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
    static let leaderPhone = "0551234567"

    static let child = Child(
        id: "student_mock",
        name: "سارة أحمد",
        initial: "س",
        grade: "الصف الثالث الابتدائي",
        shortGrade: "الصف الثالث",
        school: "مدرسة النور الابتدائية",
        bus: "رقم ١٢",
        card: "مفعّلة · ٤٨٢١",
        pickup: "المنزل · ٦:٤٠ ص"
    )

    // بيانات المدرسة
    static let schoolName = "مدرسة النور الابتدائية"

}
