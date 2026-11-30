import SwiftUI

// التواصل مع قائد المركبة
struct ContactLeaderView: View {
    @StateObject private var viewModel = ContactLeaderViewModel()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                leaderHeader
                contactButtons
                quickMessagesSection
                Text("رسائلك تصل لقائد المركبة وتُحفظ لدى المدرسة")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            .foregroundStyle(Color.textPrimary)
            .padding(24)
        }
        .background(Color.appBackground)
        .navigationTitle("قائد المركبة")
        .navigationBarTitleDisplayMode(.inline)
        .alert("تم إرسال الرسالة", isPresented: $viewModel.isShowingSentAlert) {
            Button("تم") {}
        } message: {
            Text(viewModel.sentMessage ?? "")
        }
    }

    private var leaderHeader: some View {
        VStack(spacing: 8) {
            InitialAvatar(initial: "م", size: 88)
            Text(MockData.leaderName)
                .font(.title2.bold())
            Text("قائد المركبة · باص رقم ١٢")
                .foregroundStyle(Color.textSecondary)
        }
    }

    // اتصال ورسالة SMS
    private var contactButtons: some View {
        HStack(spacing: 12) {
            Link(destination: ContactLinks.callLeader) {
                ContactButtonLabel(title: "اتصال", icon: "phone.fill", foreground: .white, background: .safe)
            }
            Link(destination: ContactLinks.messageLeader) {
                ContactButtonLabel(title: "رسالة", icon: "message.fill", foreground: .brandPrimary, background: .brandLight)
            }
        }
    }

    private var quickMessagesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("رسائل سريعة")
                .font(.headline)
            Text("اضغط على الرسالة لإرسالها مباشرة")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
            ForEach(viewModel.quickMessages, id: \.self) { message in
                QuickMessageRow(text: message) { viewModel.send(message) }
            }
        }
    }
}

// شكل زر الاتصال/الرسالة (كان مكرر مرتين)
private struct ContactButtonLabel: View {
    let title: String
    let icon: String
    let foreground: Color
    let background: Color

    var body: some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(background, in: RoundedRectangle(cornerRadius: 16))
    }
}

// رسالة سريعة وحدة
private struct QuickMessageRow: View {
    let text: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(text)
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                IconCircle(systemName: "paperplane.fill", color: .brandPrimary, background: .brandLight, size: 32)
            }
            .cardStyle(padding: 12)
        }
    }
}

#Preview {
    NavigationStack { ContactLeaderView() }.previewEnvironment()
}
