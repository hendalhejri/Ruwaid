import SwiftUI

// قائمة الطلاب مع البحث
struct SchoolStudentsView: View {
    @EnvironmentObject private var dashboard: SchoolDashboardViewModel   // كل الطلاب ومكانهم
    @StateObject private var viewModel = SchoolStudentsViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(viewModel.filteredStudents(from: dashboard.studentRows)) { StudentRow(student: $0) }
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("الطلاب")
        .searchable(text: $viewModel.searchText, prompt: "ابحث باسم الطالب")
    }
}

#Preview {
    NavigationStack { SchoolStudentsView() }.previewEnvironment()
}
