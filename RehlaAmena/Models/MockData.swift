import Foundation                                      // نحتاجه للأنواع الأساسية

// بيانات تجريبية مؤقتة، تنستبدل لاحقاً ببيانات الحساسات (البطاقة، الوزن، GPS)
// ملف بيانات فقط — بدون أي منطق
enum MockData {
    // ===== هويات تجريبية للتنبيهات (لين يصير عندنا تسجيل دخول حقيقي) =====
    static let currentParentId = "parent_um_sara"      // ولي الأمر اللي مسجّل دخول حاليًا

    // طفل ولي الأمر الحالي — التنبيهات توصل له
    static let demoStudentId = "student_sara"
    static let demoStudent = StudentProfile(name: "سارة", parentId: currentParentId, busId: "bus_12", stopId: "stop_home_07", grade: "الثالث", stopName: "حي الملقا · المنزل")

    // طفل لولي أمر ثاني — نستخدمه في العرض عشان نثبت إن التنبيه ما يوصل لغير صاحبه
    static let otherStudentId = "student_reem"
    static let otherStudent = StudentProfile(name: "ريم", parentId: "parent_um_reem", busId: "bus_12", stopId: "stop_home_03", grade: "الثالث", stopName: "حي الملقا · شارع الأمير")

    // ===== بيانات عرض أولياء الأمور والطلاب (يكتبها DemoDataSeeder في Firebase) =====
    static let demoBusId = "bus_12"                    // حافلة طلاب العرض — لازم تطابق busId سائق حقيقي في /data/drivers

    static let seedParents: [String: ParentProfile] = [
        currentParentId: ParentProfile(name: "أم سارة", phone: "0550001111"),
        "parent_um_reem": ParentProfile(name: "أم ريم", phone: "0550002222"),
        "parent_abu_leen": ParentProfile(name: "أبو لين", phone: "0550003333"),
        "parent_um_yara": ParentProfile(name: "أم يارا", phone: "0550004444")
    ]

    // ثلاث طالبات في حافلة ١٢، وطالبة في حافلة ٧ (ما تظهر لسائق ١٢)
    static let seedStudents: [String: StudentProfile] = [
        demoStudentId: demoStudent,
        otherStudentId: otherStudent,
        "student_leen": StudentProfile(name: "لين", parentId: "parent_abu_leen", busId: demoBusId, stopId: "stop_home_05", grade: "الثاني", stopName: "حي الملقا · مسجد النور"),
        "student_yara": StudentProfile(name: "يارا", parentId: "parent_um_yara", busId: "bus_7", stopId: "stop_home_21", grade: "الخامس", stopName: "حي النرجس")
    ]

    // حالة الرحلة التجريبية: ركبت وجلست ولم تصل بعد (كانت LiveTrip.mock)
    static let liveTrip = LiveTrip(boarded: true, boardedAt: "٦:٤٢ ص", seated: true, seatedAt: "٦:٤٣ ص")

    // مواقع تجريبية في الرياض للخريطة (كانت داخل MapScreen)
    static let homeCoordinate = Coordinate(latitude: 24.7050, longitude: 46.6700)          // المنزل
    static let fallbackBusCoordinate = Coordinate(latitude: 24.7140, longitude: 46.6790)   // الباص لو ما وصل GPS
    static let schoolCoordinate = Coordinate(latitude: 24.7240, longitude: 46.6860)        // المدرسة

    // ملخص السجل (كان مكتوب داخل HistoryView)
    static let historySummary = HistorySummary(completedTrips: "٨", absences: "١", alerts: "٠")

    static let parentName = "أم سارة"
    static let parentPhone = "٠٥٥ ١٢٣ ٤٥٦٧"
    static let leaderName = "محمد العتيبي"
    static let leaderPhone = "0551234567"

    static let child = Child(
        name: "سارة أحمد",
        initial: "س",
        grade: "الصف الثالث الابتدائي",
        school: "مدرسة النور الابتدائية",
        bus: "رقم ١٢",
        card: "مفعّلة · ٤٨٢١",
        seat: "رقم ٧",
        pickup: "المنزل · ٦:٤٠ ص"
    )

    static let yesterday: [TripEvent] = [
        TripEvent(icon: "house.fill", title: "وصلت سارة البيت", detail: "وصلت بسلام", time: "١:٠٦ م", kind: .safe),
        TripEvent(icon: "graduationcap", title: "وصلت سارة المدرسة", detail: "وصلت بسلام", time: "٧:١٠ ص", kind: .safe),
        TripEvent(icon: "creditcard", title: "ركبت سارة الباص", detail: "مرّرت بطاقتها عند الباب", time: "٦:٤٠ ص", kind: .info)
    ]

    static let alerts: [AttentionAlert] = [
        AttentionAlert(icon: "timer", title: "الباص متأخر قليلاً", detail: "يتوقع وصوله ٧:٢٥ ص بدل ٧:١٥ ص", actionTitle: "تابع على الخريطة", action: .map, kind: .warning),
        AttentionAlert(icon: "person.fill", title: "لم نتأكد من جلوس سارة بعد", detail: "أرسلنا تنبيهاً لقائد المركبة للتأكد", actionTitle: "تواصل مع قائد المركبة", action: .contactLeader, kind: .warning),
        AttentionAlert(icon: "person.crop.circle", title: "سارة لم تركب الباص اليوم", detail: "إذا كانت غائبة، يمكنك إبلاغ المدرسة", actionTitle: "أبلغ عن غياب", action: .reportAbsence, kind: .warning),
        AttentionAlert(icon: "phone.fill", title: "يرجى التحقق من الباص", detail: "رُصد وجود على المقعد بعد نهاية الرحلة، وأبلغنا قائد المركبة والمدرسة", actionTitle: "اتصل بقائد المركبة", action: .callLeader, kind: .important)
    ]

    static let history: [HistoryDay] = [
        HistoryDay(title: "اليوم، الثلاثاء ٤ نوفمبر", trips: [
            HistoryTrip(label: "الذهاب", value: "٦:٤٢ ص ← ٧:١٢ ص", status: .done),
            HistoryTrip(label: "العودة", value: "لم تبدأ بعد", status: .pending)
        ]),
        HistoryDay(title: "الاثنين ٣ نوفمبر", trips: [
            HistoryTrip(label: "الذهاب", value: "٦:٤٠ ص ← ٧:١٠ ص", status: .done),
            HistoryTrip(label: "العودة", value: "١:٠٥ م ← ١:٠٦ م", status: .done)
        ]),
        HistoryDay(title: "الأحد ٢ نوفمبر", trips: [
            HistoryTrip(label: "اليوم كامل", value: "غياب، تم إبلاغ المدرسة مسبقاً", status: .absent)
        ]),
        HistoryDay(title: "الخميس ٣٠ أكتوبر", trips: [
            HistoryTrip(label: "الذهاب", value: "٦:٤٣ ص ← ٧:١٣ ص", status: .done),
            HistoryTrip(label: "العودة", value: "١:٠٤ م ← ١:٠٧ م", status: .done)
        ])
    ]

    // بيانات المدرسة
    static let schoolName = "مدرسة النور الابتدائية"

    static let buses: [Bus] = [
        Bus(number: "١٢", leader: "محمد العتيبي", area: "حي الملقا", onBoard: 18, total: 20, progress: 0.6, eta: "٧:١٥ ص", needsAttention: true),
        Bus(number: "٧", leader: "خالد القحطاني", area: "حي النرجس", onBoard: 22, total: 22, progress: 0.8, eta: "٧:١٠ ص", needsAttention: false),
        Bus(number: "٣", leader: "عبدالله الشهري", area: "حي الياسمين", onBoard: 15, total: 16, progress: 0.35, eta: "٧:٢٠ ص", needsAttention: false),
        Bus(number: "٩", leader: "فهد الدوسري", area: "حي العارض", onBoard: 19, total: 19, progress: 1, eta: "وصل", needsAttention: false)
    ]

    static let students: [Student] = [
        Student(name: "سارة أحمد", grade: "الثالث", bus: "١٢", status: .seated),
        Student(name: "ريم خالد", grade: "الثالث", bus: "١٢", status: .boarded),
        Student(name: "لين محمد", grade: "الثاني", bus: "١٢", status: .notBoarded),
        Student(name: "جود فيصل", grade: "الرابع", bus: "١٢", status: .absent),
        Student(name: "نورة سعد", grade: "الأول", bus: "١٢", status: .seated),
        Student(name: "يارا ناصر", grade: "الخامس", bus: "٧", status: .seated),
        Student(name: "دانة علي", grade: "الثالث", bus: "٣", status: .seated),
        Student(name: "هيا عمر", grade: "السادس", bus: "٩", status: .arrived)
    ]

    static let schoolAlerts: [AttentionAlert] = [
        AttentionAlert(icon: "person.fill", title: "ريم خالد ركبت ولم يتأكد جلوسها", detail: "باص ١٢ · أرسلنا تنبيهاً لقائد المركبة", actionTitle: "اتصل بقائد المركبة", action: .callLeader, kind: .warning),
        AttentionAlert(icon: "person.crop.circle", title: "لين محمد لم تركب الباص", detail: "باص ١٢ · تم إشعار ولي الأمر", actionTitle: "اتصل بقائد المركبة", action: .callLeader, kind: .warning),
        AttentionAlert(icon: "timer", title: "باص ٣ متأخر قليلاً", detail: "يتوقع وصوله ٧:٢٠ ص بدل ٧:١٠ ص", actionTitle: "اتصل بقائد المركبة", action: .callLeader, kind: .warning)
    ]

    static let quickMessages = [
        "سارة ستتأخر ٥ دقائق",
        "سارة لن تركب الباص اليوم",
        "يرجى التأكد من جلوس سارة",
        "سأستلم سارة بنفسي اليوم"
    ]
}
