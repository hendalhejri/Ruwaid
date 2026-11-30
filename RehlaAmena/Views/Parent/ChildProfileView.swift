import SwiftUI

// ملف الطفل
struct ChildProfileView: View {
    @EnvironmentObject private var session: LiveTripViewModel
    private let child = MockData.child

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                profileHeader
                childDetails
                VStack(alignment: .leading, spacing: 8) {
                    Text("قائد المركبة")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.textSecondary)
                    LeaderRow()
                        .cardStyle()
                }
                reportAbsenceButton
            }
            .foregroundStyle(Color.textPrimary)
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("ملف الطفل")
        .navigationBarTitleDisplayMode(.inline)
    }

    // الصورة والاسم والحالة
    private var profileHeader: some View {
        VStack(spacing: 8) {
            InitialAvatar(initial: child.initial, size: 92, color: .white, background: .brandPrimary)
            Text(child.name)
                .font(.title2.bold())
            Text(child.grade)
                .foregroundStyle(Color.textSecondary)
            Label(session.trip.statusTitle, systemImage: "circle.fill")
                .labelStyle(StatusLabelStyle())
                .font(.footnote.bold())
                .foregroundStyle(session.trip.statusKind.color)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(session.trip.statusKind.lightColor, in: Capsule())
        }
    }

    // معلومات الطفل
    private var childDetails: some View {
        VStack(spacing: 0) {
            InfoRow(icon: "graduationcap", label: "المدرسة", value: child.school)
            Divider()
            InfoRow(icon: "bus", label: "الباص", value: child.bus)
            Divider()
            InfoRow(icon: "creditcard", label: "بطاقة الطالب", value: child.card)
            Divider()
            InfoRow(icon: "person.fill", label: "المقعد", value: child.seat)
            Divider()
            InfoRow(icon: "house.fill", label: "نقطة الركوب", value: child.pickup)
        }
        .cardStyle(padding: 16)
    }

    private var reportAbsenceButton: some View {
        NavigationLink {
            AbsenceReportView()
        } label: {
            Text("أبلغ عن غياب")
                .font(.headline)
                .foregroundStyle(Color.brandPrimary)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.brandPrimary, lineWidth: 1.5) }
        }
    }
}

#Preview {
    NavigationStack { ChildProfileView() }.previewEnvironment()
}
