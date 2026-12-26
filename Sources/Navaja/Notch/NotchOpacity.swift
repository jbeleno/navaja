import SwiftUI

/// Cuánto tapa el cristal del notch: se guarda y vale para todas las pantallas.
enum NotchOpacity {
    static let key = "notch.opacidad"
    static let standard = 0.65
    /// Por debajo, el texto blanco se pierde sobre una página blanca.
    static let range = 0.35...1.0
}

/// Barra para ajustarla viendo el resultado; doble clic vuelve a la de fábrica.
struct OpacityControl: View {
    @Binding var isAdjusting: Bool
    @AppStorage(NotchOpacity.key) private var opacity = NotchOpacity.standard

    private static let width: CGFloat = 96
    private static let knob: CGFloat = 14
    private var fraction: CGFloat {
        let range = NotchOpacity.range
        return min(max((opacity - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    }

    var body: some View {
        HStack(spacing: 8) {
            Text("Opacidad").font(NotchStyle.caption).foregroundStyle(NotchStyle.secondary)
            ZStack(alignment: .leading) {
                LevelBar(value: (fraction * (Self.width - Self.knob) + Self.knob / 2) / Self.width)
                Circle().fill(.white)
                    .frame(width: Self.knob, height: Self.knob)
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 0.5)
                    .offset(x: fraction * (Self.width - Self.knob))
            }
            .frame(width: Self.width, height: 18)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    isAdjusting = true
                    set((drag.location.x - Self.knob / 2) / (Self.width - Self.knob))
                }
                .onEnded { _ in isAdjusting = false })
            .simultaneousGesture(TapGesture(count: 2).onEnded { opacity = NotchOpacity.standard })
        }
        .help("Doble clic: como venía")
        .accessibilityElement()
        .accessibilityLabel("Opacidad del notch")
        .accessibilityValue("\(Int(fraction * 100)) %")
        .accessibilityAdjustableAction { set(fraction + ($0 == .increment ? 0.1 : -0.1)) }
    }

    private func set(_ fraction: CGFloat) {
        let range = NotchOpacity.range
        opacity = range.lowerBound + min(max(fraction, 0), 1) * (range.upperBound - range.lowerBound)
    }
}
