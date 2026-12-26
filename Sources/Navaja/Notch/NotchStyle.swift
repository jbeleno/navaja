import SwiftUI

/// Colores y letra del notch abierto. Sobre cristal el gris flojo no se
/// lee: lo secundario va claro y nada baja de 12 puntos.
enum NotchStyle {
    static let secondary = SecondaryText()
    /// Vencidos, errores y batería baja: el rojo del sistema no llega a 4,5:1 sobre el cristal.
    static let alert = Color(red: 1, green: 0.62, blue: 0.56)
    static let faint = Color.white.opacity(0.45)
    static let fill = Color.white.opacity(0.13)
    static let hover = Color.white.opacity(0.24)
    static let track = Color.white.opacity(0.22)
    static let ink = Color(red: 16 / 255, green: 21 / 255, blue: 26 / 255)

    static let caption = Font.system(size: 12)
    static let body = Font.system(size: 13)
    static let heading = Font.system(size: 14, weight: .semibold)
    static let figure = Font.system(size: 28, weight: .semibold).monospacedDigit()
}

/// Más claro cuanto más deja ver el cristal, para no bajar de 4,5:1 sobre una
/// página blanca; blanco entero con «aumentar contraste».
struct SecondaryText: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        guard environment.colorSchemeContrast != .increased else { return .white }
        return .white.opacity(Self.strength(notchOpacity: environment.notchOpacity))
    }

    static func strength(notchOpacity: Double) -> Double {
        let missing = max(0, NotchOpacity.standard - notchOpacity) / (NotchOpacity.standard - NotchOpacity.range.lowerBound)
        return 0.76 + 0.2 * min(missing, 1)
    }
}

extension EnvironmentValues {
    /// Cuánto tapa el cristal que hay detrás del texto.
    @Entry var notchOpacity = 1.0
}

/// Botón de cápsula; el elegido va en blanco.
struct ChipStyle: ButtonStyle {
    var isSelected = false
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        Chip(configuration: configuration, isSelected: isSelected, fillsWidth: fillsWidth)
    }

    private struct Chip: View {
        let configuration: Configuration
        let isSelected: Bool
        let fillsWidth: Bool
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                .lineLimit(1)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .padding(.horizontal, fillsWidth ? 4 : 12)
                .frame(height: 26)
                .foregroundStyle(isSelected ? NotchStyle.ink : .white)
                .background(isSelected ? .white : isHovered ? NotchStyle.hover : NotchStyle.fill, in: Capsule())
                .contentShape(Capsule())
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
                .onHover { isHovered = $0 }
        }
    }
}

/// Barra de nivel: batería, memoria, canción.
struct LevelBar: View {
    let value: Double
    var color = Color.white

    var body: some View {
        GeometryReader { proxy in
            Capsule().fill(NotchStyle.track)
                .overlay(alignment: .leading) {
                    Capsule().fill(color).frame(width: proxy.size.width * min(max(value, 0), 1))
                }
        }
        .frame(height: 5)
    }
}

/// Raya vertical entre las dos mitades de una sección.
struct SectionDivider: View {
    var body: some View {
        Rectangle().fill(NotchStyle.track).frame(width: 1)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
