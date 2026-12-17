import SwiftUI

struct IconButton: View {
    let symbol: String
    let label: LocalizedStringKey
    var size: CGFloat = 15
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .frame(width: max(size + 10, 28), height: max(size + 6, 28))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }
}
