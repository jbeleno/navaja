import AppKit

/// Medidas del notch de una pantalla. En las pantallas con notch se usa el
/// hueco real (entre `auxiliaryTopLeftArea` y `auxiliaryTopRightArea`, la
/// misma API pública que usan Alcove y Boring Notch). En las demás se
/// simula una pestaña del alto de la barra de menús.
struct NotchGeometry: Equatable {
    let screenFrame: NSRect
    let hasNotch: Bool
    let notchSize: CGSize

    static let expandedSize = CGSize(width: 560, height: 234)
    /// La fila de iconos es algo más alta que el notch real.
    var tabRowHeight: CGFloat { max(notchSize.height, 30) + 5 }
    /// El notch cerrado sobresale del real: la mascota, siempre a la derecha;
    /// la carátula, a la izquierda mientras suena música.
    static let mascotWing: CGFloat = 38
    static let artworkWing: CGFloat = 34
    /// La del personaje cuando se pasea al lado izquierdo.
    static let walkWing: CGFloat = 30

    struct Wings: Equatable {
        var left: CGFloat
        var right: CGFloat
    }

    init(screenFrame: NSRect, notchSize: CGSize) {
        self.screenFrame = screenFrame
        self.notchSize = notchSize
        hasNotch = true
    }

    init(screen: NSScreen) {
        screenFrame = screen.frame
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea, screen.safeAreaInsets.top > 0 {
            hasNotch = true
            notchSize = CGSize(width: right.minX - left.maxX, height: screen.safeAreaInsets.top)
        } else {
            hasNotch = false
            let menuBar = max(screen.frame.maxY - screen.visibleFrame.maxY, 24)
            notchSize = CGSize(width: 190, height: menuBar)
        }
    }

    static func wings(musicPlaying: Bool, walking: Bool = false) -> Wings {
        Wings(left: musicPlaying ? artworkWing : walking ? walkWing : 0, right: mascotWing)
    }

    func closedSize(_ wings: Wings) -> CGSize {
        CGSize(width: notchSize.width + wings.left + wings.right, height: notchSize.height)
    }

    /// La ventana cerrada es simétrica respecto al notch real; la forma va
    /// desplazada dentro hacia el ala más ancha (`closedOffset`).
    func closedWindowFrame(_ wings: Wings) -> NSRect {
        frame(for: CGSize(width: notchSize.width + 2 * max(wings.left, wings.right), height: notchSize.height))
    }

    static func closedOffset(_ wings: Wings) -> CGFloat {
        (wings.right - wings.left) / 2
    }

    private static let noticeMaxWidth: CGFloat = 440
    /// Icono y márgenes de los lados.
    private static let noticePadding: CGFloat = 64

    /// Tamaño del notch mientras enseña un aviso: más ancho que el notch
    /// (para que el texto no quede detrás de la cámara) y una franja abajo,
    /// de dos líneas si no cabe en una. El ancho se estima por el número de
    /// letras: no hace falta exactitud.
    func noticeSize(for text: String) -> CGSize {
        let estimated = CGFloat(text.count) * 7 + Self.noticePadding
        return CGSize(width: min(max(estimated, notchSize.width + 2 * Self.mascotWing), Self.noticeMaxWidth),
                      height: notchSize.height + (estimated > Self.noticeMaxWidth ? 46 : 30))
    }

    /// Rectángulo pegado arriba y centrado en la pantalla.
    func frame(for size: CGSize) -> NSRect {
        NSRect(x: screenFrame.midX - size.width / 2, y: screenFrame.maxY - size.height, width: size.width, height: size.height)
    }

    /// Zona que abre el notch al pasar el ratón: el notch y un poco
    /// alrededor, menos por la derecha, que es de la mascota (allí el ratón
    /// la saluda y el clic le hace cosquillas).
    var hotZone: NSRect {
        let notch = frame(for: notchSize)
        return NSRect(x: notch.minX - 12, y: notch.minY - 4, width: notch.width + 14, height: notch.height + 8)
    }
}
