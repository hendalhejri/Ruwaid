import Combine                                         // ObservableObject و @Published

// قائمة طلاب المدرسة مع البحث
@MainActor
final class SchoolStudentsViewModel: ObservableObject {
    @Published var searchText = ""                     // نص البحث

    // يفلتر الطلاب حسب الاسم (لو البحث فاضي نرجّع الكل)
    func filteredStudents(from students: [Student]) -> [Student] {
        searchText.isEmpty ? students : students.filter { $0.name.contains(searchText) }
    }
}
