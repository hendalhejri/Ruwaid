import Foundation                                      // الأنواع الأساسية

// طالب مع معرّفه في /data/students
struct IdentifiedStudent {
    let id: String                                     // studentId
    let profile: StudentProfile                        // بياناته
}

// أطفال ولي أمر: childIds من /data/parents ثم بياناتهم من /data/students
protocol FamilyDirectory {
    func children(ofParent parentId: String) async throws -> [IdentifiedStudent]   // بنفس ترتيب childIds
}

final class FamilyService: FamilyDirectory {
    private let parents: ParentDirectory               // /data/parents
    private let students: StudentDirectory             // /data/students

    convenience init() {
        self.init(parents: FirebaseParentService(), students: FirebaseStudentService())
    }

    init(parents: ParentDirectory, students: StudentDirectory) {
        self.parents = parents
        self.students = students
    }

    // قراءة جديدة كل مرة (مو من الكاش) لأن status الطالب يتغير مع كل ركوب ونزول
    func children(ofParent parentId: String) async throws -> [IdentifiedStudent] {
        let childIds = try await parents.parent(withId: parentId)?.childIds ?? []   // ولي أمر بدون أطفال = قائمة فاضية
        let allStudents = try await students.allStudents()                         // طلب واحد بدل طلب لكل طفل
        return childIds.compactMap { id in allStudents[id].map { IdentifiedStudent(id: id, profile: $0) } }   // طفل محذوف = نتجاوزه
    }
}
