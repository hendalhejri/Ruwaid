import Foundation                                      // الأنواع الأساسية

// اللي تعرضه شاشات المدرسة
extension LiveTripViewModel {

    // تنبيهات المدرسة: تجريبية بدون Firebase، أو تنبيهات ولي الأمر بصيغة المدرسة
    var schoolAlerts: [AttentionAlert] {
        guard Config.Firebase.isConfigured else { return MockData.schoolAlerts }
        return parentAlerts.map(makeSchoolAlert)
    }

    // تنبيه ولي الأمر → تنبيه المدرسة (نضيف اسم الطالب ورقم الباص)
    private func makeSchoolAlert(from alert: AttentionAlert) -> AttentionAlert {
        AttentionAlert(icon: alert.icon,
                       title: "\(MockData.child.name): \(alert.title)",
                       detail: "باص ١٢ · \(alert.detail)",
                       actionTitle: "اتصل بقائد المركبة",
                       action: .callLeader,
                       kind: alert.kind)
    }

    // طلاب المدرسة، وحالة الطفل المتابَع تجي من الحساسات
    var students: [Student] {
        MockData.students.map(applyingLiveStatus)
    }

    // يبدّل حالة الطفل المتابَع فقط
    private func applyingLiveStatus(to student: Student) -> Student {
        guard student.name == MockData.child.name else { return student }
        return Student(name: student.name, grade: student.grade, bus: student.bus, status: studentStatus)
    }

    // طلاب باص معيّن
    func students(onBus busNumber: String) -> [Student] {
        students.filter { $0.bus == busNumber }
    }

    // MARK: - ملخص الباصات (كان الحساب يتكرر في شاشتين)

    var busCount: Int { MockData.buses.count }                                  // عدد الباصات
    var studentsOnBoardCount: Int { MockData.buses.reduce(0) { $0 + $1.onBoard } } // الطلاب الراكبين
    var totalStudentsCount: Int { MockData.buses.reduce(0) { $0 + $1.total } }     // إجمالي الطلاب
}
