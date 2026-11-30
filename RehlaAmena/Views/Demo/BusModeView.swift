// =====================================================================
// BusModeView — "وضع الباص": الشاشة فقط
// المنطق في BusModeViewModel، والـ GPS في LocationService، والإرسال في FirebaseTripService
// =====================================================================

import SwiftUI

struct BusModeView: View {
    @StateObject private var viewModel = BusModeViewModel()   // الشاشة تملك الـ ViewModel طول ما هي مفتوحة

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "bus.fill")
                .font(.system(size: 60))
                .foregroundStyle(viewModel.isRunning ? .green : .gray)     // أخضر وقت الرحلة
            Text(viewModel.statusTitle)
                .font(.title2.bold())
            if let coordinates = viewModel.coordinatesText {              // يظهر بعد أول موقع
                Text(coordinates)
                    .font(.system(.body, design: .monospaced))            // خط ثابت العرض للأرقام
            }
            if let accuracy = viewModel.accuracyText {
                Text(accuracy)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(viewModel.sentCountText)
            if let error = viewModel.errorMessage {                       // الخطأ بالأحمر (نفس المكان القديم)
                Text(error)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
            }
            Button(viewModel.toggleButtonTitle, action: viewModel.toggleTrip)
                .buttonStyle(.borderedProminent)
                .tint(viewModel.isRunning ? .red : .green)                // أحمر للإيقاف
        }
        .padding()
        .onDisappear { viewModel.stop() }                                 // نوقف الـ GPS لو طلعنا
    }
}

#Preview {
    BusModeView()
}
