// =====================================================================
// TripReplayView — "إعادة رحلة حقيقية": الشاشة فقط
// المنطق في TripReplayViewModel، وقراءة الملف في TripFileLoader
// البيانات من Geolife (Microsoft Research)، الملف في Resources/demo_bus_trip.csv
// =====================================================================

import SwiftUI

struct TripReplayView: View {
    @StateObject private var viewModel = TripReplayViewModel()

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill")   // أيقونة مسار
                .font(.system(size: 50))
                .foregroundStyle(viewModel.isRunning ? .green : .gray)
            Text("إعادة رحلة باص حقيقية")
                .font(.title2.bold())
            Text("بيانات Geolife — Microsoft Research")      // نذكر المصدر
                .font(.caption)
                .foregroundStyle(.secondary)
            ProgressView(value: viewModel.progress)
            Text(viewModel.positionText)
                .font(.system(.body, design: .monospaced))
            speedPicker
            Text(viewModel.sentCountText)
            if let error = viewModel.errorMessage {          // الخطأ بالأحمر (نفس المكان القديم)
                Text(error).foregroundStyle(.red).multilineTextAlignment(.center)
            }
            Button(viewModel.toggleButtonTitle, action: viewModel.toggleReplay)
                .buttonStyle(.borderedProminent)
                .tint(viewModel.isRunning ? .red : .green)
                .disabled(!viewModel.canStart)               // ما يشتغل لو الملف ما انقرى
        }
        .padding()
        .onAppear { viewModel.loadTrip() }                   // نقرأ الملف أول ما تنفتح
        .onDisappear { viewModel.stop() }                    // نوقف لو طلعنا
    }

    // اختيار سرعة الإعادة (×1، ×5، ×20)
    private var speedPicker: some View {
        Picker("التسريع", selection: $viewModel.speedMultiplier) {
            ForEach(viewModel.speedOptions, id: \.self) { option in
                Text("×\(Int(option))").tag(option)
            }
        }
        .pickerStyle(.segmented)
        .disabled(viewModel.isRunning)                       // ما نغيّرها والرحلة شغالة
    }
}

#Preview {
    TripReplayView()
}
