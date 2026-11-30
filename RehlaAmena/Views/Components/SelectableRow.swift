import SwiftUI

// صف اختيار بدائرة — مشترك بين بلاغ الغياب والمحاكاة
struct SelectableRow: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .fontWeight(isSelected ? .bold : .regular)
                    .foregroundStyle(Color.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.brandPrimary : Color.borderDefault)
            }
            .padding(.vertical, 12)
        }
    }
}
