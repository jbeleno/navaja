import AppKit

extension NSScreen {
    /// La pantalla en la que está el ratón.
    static var underMouse: NSScreen? {
        screens.first { $0.frame.containsMouse(NSEvent.mouseLocation) } ?? main
    }
}

extension NSRect {
    /// En lo más alto de una pantalla el ratón marca y = maxY, y `contains`
    /// deja ese borde fuera; `NSMouseInRect` lo cuenta como dentro.
    func containsMouse(_ point: NSPoint) -> Bool {
        NSMouseInRect(point, self, false)
    }
}
