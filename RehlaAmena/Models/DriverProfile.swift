// بيانات سائق من /data/drivers/{driverKey} — الحافلة ما تنحفظ هنا، تتحدد من /data/buses
struct DriverProfile {
    let code: String                                   // رمز الدخول (مثل 1001)
    let name: String?                                  // اسم السائق (اختياري)
    let phone: String?                                 // جواله (اختياري)
    let isSubstitute: Bool                             // سائق احتياطي بدون حافلة ثابتة؟
}

// السائق مع مفتاحه في Firebase
struct IdentifiedDriver {
    let id: String                                     // مفتاح السائق تحت /data/drivers
    let profile: DriverProfile                         // بياناته
}

// تكليف سائق بديل لحافلة — القيم الفاضية "" تعني ما فيه تكليف
struct SubstituteAssignment: Codable {
    let driverId: String                               // السائق البديل
    let from: String                                   // من يوم yyyy-MM-dd
    let to: String                                     // إلى يوم yyyy-MM-dd (شامل)
}

// بيانات حافلة من /data/buses/{busId} — كل الحقول اختيارية عشان أي صيغة تنقرى
struct BusProfile: Codable {
    let number: String?                                // رقم الحافلة المعروض (لو موجود)
    let plate: String?                                 // اللوحة مثل "أ ب ج 1001"
    let schoolId: String?                              // المدرسة (اسمها في /data/schools)
    let schoolName: String?                            // اسم المدرسة لو انحفظ مباشرة
    let primaryDriverId: String?                       // السائق الأساسي
    let studentCount: Int?                             // عدد الطلاب المسجّلين
    let substitute: SubstituteAssignment?              // تكليف البديل (لو فيه)
}

// بيانات ولي أمر من /data/parents/{parentId}
struct ParentProfile: Codable {
    let name: String                                   // الاسم
    let phone: String                                  // الجوال بأرقام إنجليزية (للاتصال)
    let childIds: [String]?                            // أطفاله في /data/students
}
