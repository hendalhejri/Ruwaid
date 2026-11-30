import Foundation                                      // الأنواع الأساسية

// اللي تعرضه شاشات المدرسة
extension LiveTripViewModel {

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
