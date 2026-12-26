import SwiftUI

/// Lupa del modo Color: los píxeles de alrededor ampliados (sin suavizar),
/// el del centro marcado, y su HEX y RGB debajo.
struct ColorLoupe: View {
    let patch: CGImage
    let color: PickedColor
    static let size: CGFloat = 110

    var body: some View {
        VStack(spacing: 0) {
            Image(decorative: patch, scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: Self.size, height: Self.size)
                .overlay {
                    // El píxel del centro (la lupa enseña 11 × 11).
                    Rectangle()
                        .strokeBorder(.white, lineWidth: 1.5)
                        .shadow(color: .black, radius: 1)
                        .frame(width: Self.size / 11, height: Self.size / 11)
                }
            VStack(spacing: 1) {
                Text(color.hex).font(.system(size: 12, weight: .semibold, design: .monospaced))
                Text(color.rgb).font(.system(size: 10, design: .monospaced))
            }
            .foregroundStyle(color.isLight ? .black : .white)
            .frame(width: Self.size)
            .padding(.vertical, 5)
            .background(Color(nsColor: color.nsColor))
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.white.opacity(0.8), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.4), radius: 8, y: 3)
        .allowsHitTesting(false)
    }
}
