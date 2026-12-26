import AppKit

/// Cuentagotas para cualquier sitio de la pantalla, sin capturar antes:
/// usa la lupa del propio macOS (`NSColorSampler`). Copia el HEX; con ⌥
/// pulsado al elegir, el RGB.
@MainActor
enum Eyedropper {
    private static var sampler: NSColorSampler?

    static func pick() {
        let sampler = NSColorSampler()
        self.sampler = sampler
        sampler.show { color in
            MainActor.assumeIsolated {
                self.sampler = nil
                guard let color, let picked = PickedColor(color) else { return }
                picked.copy(asRGB: NSEvent.modifierFlags.contains(.option))
            }
        }
    }
}
