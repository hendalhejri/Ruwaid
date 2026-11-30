import Foundation                                      // الأنواع الأساسية

// يكتب بيانات العرض (أولياء أمور وطلاب) في Firebase — السائقين والحافلات صارت بيانات حقيقية في /data/drivers فما نلمسها
protocol DemoDataSeeding {
    func seedDemoData() async throws                   // يكتب كل شي (آمن لو تكرر لأنه PUT يستبدل)
}

final class DemoDataSeeder: DemoDataSeeding {
    private let parents: ParentDirectory               // /data/parents
    private let students: StudentDirectory             // /data/students

    convenience init() {
        self.init(parents: FirebaseParentService(), students: FirebaseStudentService())
    }

    init(parents: ParentDirectory, students: StudentDirectory) {
        self.parents = parents
        self.students = students
    }

    func seedDemoData() async throws {
        for (id, parent) in MockData.seedParents { try await parents.saveParent(parent, withId: id) }       // أولياء الأمور
        for (id, student) in MockData.seedStudents { try await students.saveStudent(student, withId: id) }  // الطلاب
    }
}
