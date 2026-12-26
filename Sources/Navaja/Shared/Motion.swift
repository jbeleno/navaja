import AppKit

/// Ajustes → Accesibilidad → Pantalla → Reducir movimiento.
@MainActor
enum Motion {
    static var isReduced: () -> Bool = { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
}
