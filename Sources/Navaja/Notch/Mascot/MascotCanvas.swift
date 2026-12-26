import AppKit
import QuartzCore

/// Lo que el cerebro le pide a una mascota, sea la carita o un personaje.
@MainActor
protocol MascotFace: AnyObject {
    var onPoke: (() -> Void)? { get set }
    var onMenu: ((NSEvent, NSView) -> Void)? { get set }
    func show(mood: MascotMood, reaction: MascotReaction?, animated: Bool)
    /// Mira hacia el ratón (en coordenadas de pantalla); devuelve si está encima.
    func follow(_ point: NSPoint) -> Bool
    /// Si tiene ojos que parpadeen: con un dibujo no hace falta despertar la app para nada.
    var blinks: Bool { get }
    func blink()
    func beat(_ strength: Double)
    func straighten()
    func hop(height: CGFloat)
    func shake()
    func sip()
    func snore()
    func sparkle(count: Int)
}

/// Base de las dos mascotas: ocupa todo el notch cerrado (para poder pasearse
/// de un lado al otro) pero solo responde al ratón sobre el muñeco.
///
/// Toda la animación es de Core Animation: Navaja dice «salta» una vez y el
/// servidor de ventanas la dibuja, sin despertar la app en cada fotograma.
class MascotCanvas: NSView {
    var onPoke: (() -> Void)?
    var onMenu: ((NSEvent, NSView) -> Void)?

    static let sparkleColor = NSColor(red: 1, green: 0.85, blue: 0.42, alpha: 1).cgColor
    static let heartColor = NSColor(red: 1, green: 0.33, blue: 0.48, alpha: 1).cgColor
    static let sweatColor = NSColor(red: 0.5, green: 0.83, blue: 1, alpha: 1).cgColor

    override init(frame: NSRect) {
        super.init(frame: frame)
        layer = CALayer()
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError() }

    /// El muñeco, en coordenadas de la vista: lo único que se puede tocar.
    var interactiveFrame: CGRect { .zero }

    /// El sitio del ala derecha (la de siempre) y el del ala izquierda (a la que va de paseo).
    var rightSpot: CGFloat { bounds.maxX - NotchGeometry.mascotWing / 2 }
    var leftSpot: CGFloat { bounds.minX + NotchGeometry.mascotWing - NotchGeometry.walkWing / 2 }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        interactiveFrame.insetBy(dx: -3, dy: -3).contains(convert(point, from: superview)) ? self : nil
    }

    override func mouseDown(with event: NSEvent) {
        event.modifierFlags.contains(.control) ? onMenu?(event, self) : onPoke?()
    }

    override func rightMouseDown(with event: NSEvent) { onMenu?(event, self) }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        layer?.sublayers?.forEach { $0.contentsScale = scale }
    }

    func screenFrame(of rect: CGRect) -> NSRect? {
        window?.convertToScreen(convert(rect, to: nil))
    }

    /// Destellos alrededor de un punto.
    func sparkle(around center: CGPoint, count: Int, spread: CGSize = CGSize(width: 13, height: 9)) {
        for index in 0..<count {
            let star = CAShapeLayer()
            star.path = MascotPaths.sparkle(radius: .random(in: 2...3.2))
            star.fillColor = Self.sparkleColor
            let angle = CGFloat(index) / CGFloat(count) * 2 * .pi + .random(in: 0...0.8)
            star.position = CGPoint(x: center.x + cos(angle) * spread.width, y: center.y + sin(angle) * spread.height)
            star.opacity = 0
            layer?.addSublayer(star)
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.values = [0.2, 1.2, 0.2]
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 0]
            remove(star, after: [pop, fade], duration: 0.7, delay: Double(index) * 0.08)
        }
    }

    /// Un símbolo que sube y se desvanece (notas, zetas, corazones, vapor).
    func float(_ text: String, color: CGColor, from origin: CGPoint, size: CGFloat = 8, rise: CGFloat = 10) {
        let glyph = CATextLayer()
        glyph.string = text
        glyph.font = NSFont.systemFont(ofSize: size, weight: .heavy)
        glyph.fontSize = size
        glyph.foregroundColor = color
        glyph.alignmentMode = .center
        glyph.contentsScale = window?.backingScaleFactor ?? 2
        glyph.bounds = CGRect(x: 0, y: 0, width: size * CGFloat(max(text.count, 1)) + 6, height: size + 4)
        glyph.position = origin
        glyph.opacity = 0
        layer?.addSublayer(glyph)
        let up = CABasicAnimation(keyPath: "transform.translation")
        up.fromValue = NSValue(size: .zero)
        up.toValue = NSValue(size: CGSize(width: .random(in: 1...4), height: rise))
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, 0.15, 0.6, 1]
        remove(glyph, after: [up, fade], duration: 1.1)
    }

    /// Anima una capa de usar y tirar y la quita al terminar.
    func remove(_ sublayer: CALayer, after animations: [CAAnimation], duration: TimeInterval, delay: TimeInterval = 0) {
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.beginTime = CACurrentMediaTime() + delay
        group.fillMode = .backwards
        CATransaction.begin()
        CATransaction.setCompletionBlock { sublayer.removeFromSuperlayer() }
        sublayer.add(group, forKey: "life")
        CATransaction.commit()
    }

    /// Botecito: arriba y abajo con un rebote pequeño.
    static func hopAnimation(height: CGFloat) -> CAAnimation {
        let hop = CAKeyframeAnimation(keyPath: "transform.translation.y")
        hop.values = [0, height, 0, height * 0.25, 0]
        hop.keyTimes = [0, 0.35, 0.7, 0.85, 1]
        hop.duration = 0.45
        hop.isAdditive = true
        return hop
    }

    static func shakeAnimation() -> CAAnimation {
        let shake = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        shake.values = [0, 0.16, -0.14, 0.1, -0.06, 0]
        shake.duration = 0.42
        shake.isAdditive = true
        return shake
    }

    /// Golpe de música: bota y se aplasta un poco.
    static func beatAnimation(strength: Double) -> CAAnimation {
        let bounce = CAKeyframeAnimation(keyPath: "transform.translation.y")
        bounce.values = [0, 1.6 + 2.2 * strength, 0]
        bounce.keyTimes = [0, 0.35, 1]
        bounce.timingFunctions = [.init(name: .easeOut), .init(name: .easeIn)]
        bounce.isAdditive = true
        let squash = CAKeyframeAnimation(keyPath: "transform.scale.y")
        squash.values = [0.9, 1.06, 1]
        squash.keyTimes = [0, 0.35, 1]
        squash.isAdditive = true
        let group = CAAnimationGroup()
        group.animations = [bounce, squash]
        group.duration = 0.26
        return group
    }
}

extension CATransaction {
    static func withoutAnimation(_ body: () -> Void) {
        begin()
        setDisableActions(true)
        body()
        commit()
    }

    static func animating(_ duration: TimeInterval, _ body: () -> Void) {
        begin()
        setAnimationDuration(duration)
        body()
        commit()
    }
}
