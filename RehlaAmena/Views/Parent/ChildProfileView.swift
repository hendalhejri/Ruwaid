import SwiftUI

// ملف الطفل
struct ChildProfileView: View {
    let childId: String                                         // الطفل المعروض (من الرئيسية أو الإعدادات)
    @EnvironmentObject private var family: FamilyViewModel      // بيانات الأطفال الحقيقية

    // الطفل من البيانات الحقيقية (أو البيانات التجريبية لو ما تحمّل)
    private var child: Child { family.child(withId: childId) ?? MockData.child }
    private var status: (title: String, kind: EventKind) { family.status(ofChild: childId) }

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
            Label(status.title, systemImage: "circle.fill")
                .labelStyle(StatusLabelStyle())
                .font(.footnote.bold())
                .foregroundStyle(status.kind.color)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(status.kind.lightColor, in: Capsule())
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
            AbsenceReportView(preselectedChildId: childId)      // البلاغ لنفس الطفل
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
    NavigationStack { ChildProfileView(childId: "student_01") }.previewEnvironment()
}
