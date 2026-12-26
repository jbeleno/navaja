import SwiftUI

/// Pestaña de arriba: solo icono (el nombre sale al dejar el ratón encima);
/// no cabe más a los lados del notch. Se encoge al pulsar, al instante.
struct TabPill: View {
    let symbol: String
    let help: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .frame(width: 30, height: 30)
                .foregroundStyle(isSelected ? NotchStyle.ink : .white)
                .background(Circle().fill(.white.opacity(isSelected ? 1 : isHovered ? 0.18 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle())
        .onHover { isHovered = $0 }
        .help(help)
        .accessibilityLabel(help)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(.spring(response: 0.3, dampingFraction: 1), value: isSelected)
    }
}
