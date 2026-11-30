import SwiftUI

// طلاب حافلتي — القائمة جاية مفلترة من الـ ViewModel/Service (حافلة السائق فقط)
struct DriverStudentsView: View {
    @EnvironmentObject private var session: DriverSessionViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("مكان كل طالب من قارئ باب الباص وبوابة المدرسة. الغائب عليه «غائب» — لا تتوقف عند بيته")
                    .font(.footnote)
                    .foregroundStyle(Color.textSecondary)
                if let message = session.unassignedMessage, !session.isLoading {
                    InfoNoticeCard(message: message)                   // ما له حافلة اليوم
                } else if session.students.isEmpty && !session.isLoading {
                    Text("لا يوجد طلاب في هذه الحافلة")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .cardStyle()
                }
                ForEach(session.students) { DriverStudentRow(student: $0) }
            }
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("طلاب حافلتي")
    }
}

#Preview {
    NavigationStack { DriverStudentsView() }
        .environmentObject(DriverSessionViewModel(driverId: "preview"))
        .previewEnvironment()
}
