import AppKit

/// Ventana del editor de capturas. A diferencia de los otros paneles no se
/// cierra al hacer clic fuera: se cierra con Copiar, Borrar o Esc.
@MainActor
final class CaptureEditorController {
    private let panel = FloatingPanel(size: NSSize(width: 640, height: 480), closesOnResignKey: false)
    private let toolbarHeight: CGFloat = 52
    private let padding: CGFloat = 32

    func open(_ image: NSImage) {
        let model = CaptureEditorModel(image: image)
        panel.setContentSize(windowSize(for: image.size))
        panel.present(CropEditorView(model: model) { [weak self] in self?.close() })
    }

    func close() {
        panel.orderOut(nil)
    }

    /// Tan grande como la imagen, sin pasar del 80 % de la pantalla.
    private func windowSize(for image: CGSize) -> NSSize {
        let visible = NSScreen.underMouse?.visibleFrame.size ?? NSSize(width: 1440, height: 900)
        let maxWidth = visible.width * 0.8
        let maxHeight = visible.height * 0.8 - toolbarHeight
        let scale = min((maxWidth - padding) / max(image.width, 1), (maxHeight - padding) / max(image.height, 1), 1)
        return NSSize(
            width: max(image.width * scale + padding, 560),
            height: max(image.height * scale + padding, 220) + toolbarHeight
        )
    }
}
