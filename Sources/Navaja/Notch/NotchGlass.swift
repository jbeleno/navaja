import SwiftUI

/// Fondo del notch abierto: arriba negro, como el recorte real, y hacia
/// abajo se deshace en cristal oscuro, tanto como diga `NotchOpacity`. Con
/// «reducir transparencia» macOS cambia el cristal por un color liso; con
/// «aumentar contraste» no hay cristal y el borde se ve entero.
struct NotchGlass: View {
    let shape: NotchShape
    /// Donde acaba el negro: el alto de la fila de iconos.
    let solidHeight: CGFloat

    @AppStorage(NotchOpacity.key) private var chosenOpacity = NotchOpacity.standard
    @Environment(\.colorSchemeContrast) private var contrast
    private var opacity: Double { contrast == .increased ? 1 : chosenOpacity }

    private static let tint = Color(red: 14 / 255, green: 20 / 255, blue: 26 / 255)
    private static let meltHeight: CGFloat = 70

    var body: some View {
        ZStack(alignment: .top) {
            // Tapado del todo, el desenfoque sería trabajo que nadie ve.
            if opacity < 1 { BehindWindowBlur() }
            Self.tint.opacity(opacity)
            VStack(spacing: 0) {
                Color.black.frame(height: solidHeight)
                LinearGradient(colors: [.black, .black.opacity(0.5), .black.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.meltHeight)
                Spacer(minLength: 0)
            }
            edge
        }
    }

    /// El canto de luz: nada arriba, donde se funde con la pantalla. Medio
    /// trazo queda fuera del recorte.
    @ViewBuilder
    private var edge: some View {
        if contrast == .increased { shape.stroke(.white, lineWidth: 2) } else { lightEdge }
    }

    private var lightEdge: some View {
        shape.stroke(
            LinearGradient(stops: [
                .init(color: .white.opacity(0), location: 0.15),
                .init(color: .white.opacity(0.2), location: 0.6),
                .init(color: .white.opacity(0.55), location: 1),
            ], startPoint: .top, endPoint: .bottom),
            lineWidth: 2
        )
    }
}

/// Desenfoque de lo que hay detrás de la ventana. Siempre activo: el notch
/// nunca es la ventana principal, y sin esto macOS lo pintaría apagado.
private struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
