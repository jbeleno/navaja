import AppKit
import SwiftUI

/// Panel sin bordes por encima de la barra de menús, en todos los
/// escritorios y sobre apps a pantalla completa. El teclado sigue siendo de la
/// app de delante hasta que se le pide (`takeKeyboard`), y luego se le devuelve.
class NotchPanel: NSPanel {
    init(frame: NSRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        title = "Navaja"
    }

    /// Devuelve true si la tecla era para el notch.
    var onKey: ((NSEvent) -> Bool)?
    /// Un clic en otra ventana.
    var onKeyboardLost: (() -> Void)?
    private(set) var hasKeyboard = false

    func takeKeyboard() {
        guard !hasKeyboard else { return }
        hasKeyboard = true
        makeKey()
    }

    func returnKeyboard() {
        guard hasKeyboard else { return }
        hasKeyboard = false
        guard isKeyWindow else { return }
        // macOS solo se lo da a otra ventana cuando esta desaparece.
        orderOut(nil)
        orderFrontRegardless()
    }

    override func sendEvent(_ event: NSEvent) {
        if hasKeyboard, event.type == .keyDown, onKey?(event) == true { return }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        if hasKeyboard { onKeyboardLost?() }
    }

    override var canBecomeKey: Bool { hasKeyboard }
    override var canBecomeMain: Bool { false }

    /// macOS empuja las ventanas para que no tapen la barra de menús; aquí
    /// justo queremos estar encima.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }
}

/// Sin esto el primer clic en una ventana que no es la activa solo la
/// «despierta» y no pulsa el botón.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
