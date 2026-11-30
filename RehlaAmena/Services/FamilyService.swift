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

    func children(ofParent parentId: String) async throws -> [IdentifiedStudent] {
        let childIds = try await parents.parent(withId: parentId)?.childIds ?? []   // ولي أمر بدون أطفال = قائمة فاضية
        var children: [IdentifiedStudent] = []
        for childId in childIds {
            guard let profile = try await students.student(withId: childId) else { continue }   // طفل محذوف = نتجاوزه
            children.append(IdentifiedStudent(id: childId, profile: profile))
        }
        return children
    }
}
