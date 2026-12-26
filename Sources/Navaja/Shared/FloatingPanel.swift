import AppKit
import SwiftUI

/// Panel flotante estilo Spotlight: recibe el teclado sin quitarle el foco
/// a la app en la que estás, así luego se puede pegar ahí.
final class FloatingPanel: NSPanel {
    private let closesOnResignKey: Bool

    init(size: NSSize, closesOnResignKey: Bool = true) {
        self.closesOnResignKey = closesOnResignKey
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // Sin semáforo: se cierra con Esc o al hacer clic fuera, como Spotlight.
        standardWindowButton(.closeButton)?.isHidden = true
        standardWindowButton(.miniaturizeButton)?.isHidden = true
        standardWindowButton(.zoomButton)?.isHidden = true
        // Transparente para que se vea el fondo translúcido del contenido.
        isOpaque = false
        backgroundColor = .clear
    }

    /// Cada vez que se usa el panel: teclas, clics, desplazamiento.
    var onUse: (() -> Void)?
    /// Al cerrarse, por donde sea.
    var onClose: (() -> Void)?

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .keyDown, .leftMouseDown, .rightMouseDown, .scrollWheel: onUse?()
        default: break
        }
        super.sendEvent(event)
    }

    /// Se cierra al hacer clic fuera (salvo el editor de capturas).
    override func resignKey() {
        super.resignKey()
        if closesOnResignKey { orderOut(nil) }
    }

    /// Esc cierra.
    override func cancelOperation(_ sender: Any?) {
        orderOut(nil)
    }

    /// Cerrado no guarda su contenido: seguiría repintándose y con sus imágenes en memoria.
    /// Un momento después, porque lo puede haber cerrado un botón de dentro.
    override func orderOut(_ sender: Any?) {
        let wasVisible = isVisible
        super.orderOut(sender)
        guard wasVisible else { return }
        onClose?()
        DispatchQueue.main.async { [weak self] in
            guard let self, !isVisible else { return }
            contentView = nil
        }
    }

    /// `focus: false` lo muestra sin quitarle el teclado a la app de delante.
    func present<Content: View>(_ view: Content, focus: Bool = true) {
        contentView = NSHostingView(rootView: view)
        centerOnMouseScreen()
        if focus {
            makeKeyAndOrderFront(nil)
        } else {
            orderFrontRegardless()
        }
    }

    private func centerOnMouseScreen() {
        guard let visible = NSScreen.underMouse?.visibleFrame else { return center() }
        let origin = NSPoint(
            x: visible.midX - frame.width / 2,
            y: visible.midY - frame.height / 2 + visible.height * 0.1
        )
        setFrameOrigin(origin)
    }
}
