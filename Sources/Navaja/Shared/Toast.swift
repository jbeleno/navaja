import AppKit
import SwiftUI

/// Avisos cortos («Copiado», «Captura guardada»…). Si el notch está activo
/// salen en el propio notch (`presenter`); si no, como cápsula abajo.
@MainActor
enum Toast {
    enum Kind {
        case done, copied, saved, warning, awake, power
        /// Avisos de los monitores de producción (`navaja://aviso`).
        case down, alert, recovered
        /// La mascota cambió de forma o de personaje.
        case evolved
        /// Brillo del monitor externo.
        case brightness
        /// Algo que aún no ha terminado.
        case working

        var symbol: String {
            switch self {
            case .done: "checkmark.circle.fill"
            case .copied: "doc.on.doc.fill"
            case .saved: "square.and.arrow.down.fill"
            case .warning: "exclamationmark.triangle.fill"
            case .awake: "cup.and.saucer.fill"
            case .power: "powerplug.fill"
            case .down: "exclamationmark.octagon.fill"
            case .alert: "exclamationmark.triangle.fill"
            case .recovered: "checkmark.seal.fill"
            case .evolved: "sparkles"
            case .brightness: "sun.max.fill"
            case .working: "hourglass"
            }
        }

        var tint: Color {
            switch self {
            case .warning, .alert: .orange
            case .down: .red
            case .power, .evolved, .brightness, .working: .yellow
            case .awake: Color(red: 0.85, green: 0.7, blue: 0.5)
            default: .green
            }
        }

        /// Lo de producción se queda más: puede pillarte mirando otra cosa.
        var duration: Duration {
            switch self {
            case .down: .seconds(8)
            case .alert, .recovered: .seconds(5)
            case .evolved: .seconds(4)
            case .brightness: .milliseconds(1200)
            default: .milliseconds(1800)
            }
        }

        /// Un texto largo se queda lo que se tarda en leerlo, a unas 20 letras por segundo.
        func duration(for text: String) -> Duration {
            max(duration, .milliseconds(text.count * 50))
        }
    }

    /// Lo pone el notch al arrancar; devuelve false si no pudo mostrarlo.
    static var presenter: ((String, Kind) -> Bool)?
    private static var current: NSPanel?

    /// - Parameter spoken: lo que dice VoiceOver, si el texto lleva dibujos.
    static func show(_ text: String, kind: Kind = .done, spoken: String? = nil) {
        VoiceOver.announce(spoken ?? text)
        if let presenter, presenter(text, kind) { return }
        showCapsule(text, kind: kind)
    }

    private static func showCapsule(_ text: String, kind: Kind) {
        let view = NSHostingView(rootView:
            Label(text, systemImage: kind.symbol)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(2)
                .frame(width: text.count > 70 ? 520 : nil)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
        )
        let size = view.fittingSize
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.contentView = view

        if let visible = NSScreen.underMouse?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: visible.midX - size.width / 2, y: visible.minY + 80))
        }

        current?.orderOut(nil)
        current = panel
        panel.orderFrontRegardless()
        Task {
            try? await Task.sleep(for: kind.duration(for: text))
            guard current === panel else { return }
            panel.orderOut(nil)
            current = nil
        }
    }
}
