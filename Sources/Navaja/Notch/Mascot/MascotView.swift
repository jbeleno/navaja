import AppKit
import QuartzCore
import SwiftUI

/// La carita: dos ojos y una boca en el ala derecha del notch. Es la mascota
/// cuando no hay personaje elegido, o si el suyo no se pudo descargar.
final class MascotLayerView: MascotCanvas, MascotFace {
    private let head = CALayer()
    private let eyes = CALayer()
    private let leftEye = CAShapeLayer()
    private let rightEye = CAShapeLayer()
    private let mouth = CAShapeLayer()
    private let leftCheek = CAShapeLayer()
    private let rightCheek = CAShapeLayer()
    private let cup = CAShapeLayer()
    private let sweat = CAShapeLayer()
    private var expression: MascotExpression?
    private var gaze = CGPoint.zero
    private var tilt: CGFloat = 0.09

    static let headSize = CGSize(width: 26, height: 20)
    private static let white = NSColor.white.cgColor
    private static let cheekColor = NSColor(red: 1, green: 0.55, blue: 0.67, alpha: 0.55).cgColor

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var interactiveFrame: CGRect { head.frame }

    override func layout() {
        super.layout()
        CATransaction.withoutAnimation { placeHead(shifted: expression?.cup == true) }
    }

    // MARK: - Construcción

    private func build() {
        head.bounds = CGRect(origin: .zero, size: Self.headSize)
        layer?.addSublayer(head)

        eyes.frame = head.bounds
        head.addSublayer(eyes)
        for (eye, x) in [(leftEye, 8.5), (rightEye, 17.5)] {
            eye.position = CGPoint(x: x, y: 11.5)
            eye.lineWidth = 1.6
            eye.lineCap = .round
            eye.lineJoin = .round
            eyes.addSublayer(eye)
        }
        mouth.position = CGPoint(x: 13, y: 5.2)
        mouth.lineWidth = 1.4
        mouth.lineCap = .round
        head.addSublayer(mouth)

        for (cheek, x) in [(leftCheek, 3.6), (rightCheek, 22.4)] {
            cheek.path = CGPath(ellipseIn: CGRect(x: -1.9, y: -1, width: 3.8, height: 2), transform: nil)
            cheek.fillColor = Self.cheekColor
            cheek.position = CGPoint(x: x, y: 7)
            head.addSublayer(cheek)
        }
        sweat.path = MascotPaths.drop
        sweat.fillColor = Self.sweatColor
        sweat.position = CGPoint(x: 23.5, y: 15.5)
        head.addSublayer(sweat)

        cup.path = MascotPaths.cup
        cup.fillColor = nil
        cup.strokeColor = Self.white
        cup.lineWidth = 1.1
        layer?.addSublayer(cup)

        CATransaction.withoutAnimation { apply(.of(mood: .happy, reaction: nil), animated: false) }
    }

    private func placeHead(shifted: Bool) {
        head.position = CGPoint(x: rightSpot - (shifted ? 3.5 : 0), y: bounds.midY + 0.5)
        cup.position = CGPoint(x: bounds.maxX - 7, y: bounds.midY - 5)
    }

    // MARK: - Cara

    func show(mood: MascotMood, reaction: MascotReaction?, animated: Bool) {
        apply(.of(mood: mood, reaction: reaction), animated: animated)
    }

    private func apply(_ next: MascotExpression, animated: Bool) {
        guard next != expression else { return }
        let previous = expression
        expression = next
        if animated {
            // Fundido corto entre caras: los trazos no tienen los mismos puntos y no se pueden interpolar.
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.14
            [leftEye, rightEye, mouth].forEach { $0.add(fade, forKey: "fade") }
        }
        style(leftEye, next.leftEye)
        style(rightEye, next.rightEye)
        mouth.path = MascotPaths.mouth(next.mouth)
        mouth.fillColor = MascotPaths.isFilled(next.mouth) ? Self.white : nil
        mouth.strokeColor = Self.white
        leftCheek.opacity = next.cheeks ? 1 : 0
        rightCheek.opacity = next.cheeks ? 1 : 0
        sweat.opacity = next.sweat ? 1 : 0
        cup.opacity = next.cup ? 1 : 0
        if previous?.cup != next.cup {
            CATransaction.animating(animated ? 0.3 : 0) { placeHead(shifted: next.cup) }
        }
    }

    private func style(_ layer: CAShapeLayer, _ eye: MascotExpression.Eye) {
        layer.path = MascotPaths.eye(eye)
        let filled = MascotPaths.isFilled(eye)
        let color = eye == .heart ? Self.heartColor : Self.white
        layer.fillColor = filled ? color : nil
        layer.strokeColor = filled ? nil : color
    }

    /// Los ojos van hacia el ratón: cinco posiciones en horizontal y tres en
    /// vertical, y solo se anima al pasar de una a otra.
    func follow(_ point: NSPoint) -> Bool {
        guard let frame = screenFrame(of: head.frame) else { return false }
        let dx = max(-1, min(1, (point.x - frame.midX) / 260))
        let dy = max(-1, min(1, (point.y - frame.midY) / 160))
        let direction = CGPoint(x: (dx * 2).rounded() / 2, y: dy.rounded())
        if direction != gaze {
            gaze = direction
            CATransaction.animating(0.18) {
                eyes.transform = CATransform3DMakeTranslation(direction.x * 1.6, direction.y * 1.1, 0)
            }
        }
        return frame.insetBy(dx: -2, dy: -2).contains(point)
    }

    // MARK: - Animaciones cortas

    var blinks: Bool { true }

    func blink() {
        guard let expression, MascotPaths.isFilled(expression.leftEye) else { return }
        let blink = CAKeyframeAnimation(keyPath: "transform.scale.y")
        blink.values = [1, 0.1, 1]
        blink.keyTimes = [0, 0.45, 1]
        blink.duration = 0.16
        leftEye.add(blink, forKey: "blink")
        rightEye.add(blink, forKey: "blink")
    }

    /// Un golpe de la canción: bota y cambia de lado la cabeza.
    func beat(_ strength: Double) {
        head.add(Self.beatAnimation(strength: strength), forKey: "beat")
        tilt = -tilt
        CATransaction.animating(0.18) { head.setAffineTransform(CGAffineTransform(rotationAngle: tilt)) }
        if strength > 0.35 || Bool.random() {
            float("♪", color: Self.white, from: CGPoint(x: bounds.maxX - 6, y: bounds.midY - 2))
        }
    }

    func straighten() {
        CATransaction.animating(0.25) { head.setAffineTransform(.identity) }
    }

    func hop(height: CGFloat) { head.add(Self.hopAnimation(height: height), forKey: "hop") }
    func shake() { head.add(Self.shakeAnimation(), forKey: "shake") }

    func sip() {
        let lift = CAKeyframeAnimation(keyPath: "transform")
        let up = CATransform3DRotate(CATransform3DMakeTranslation(-2.5, 4, 0), 0.5, 0, 0, 1)
        lift.values = [CATransform3DIdentity, up, up, CATransform3DIdentity].map { NSValue(caTransform3D: $0) }
        lift.keyTimes = [0, 0.3, 0.7, 1]
        lift.duration = 1.1
        cup.add(lift, forKey: "sip")
        float("~", color: NSColor.white.withAlphaComponent(0.7).cgColor, from: CGPoint(x: cup.position.x, y: cup.position.y + 7), size: 7)
    }

    func snore() {
        float("z", color: NSColor.white.withAlphaComponent(0.85).cgColor, from: CGPoint(x: head.position.x + 9, y: head.position.y + 4), size: 7)
    }

    func sparkle(count: Int) {
        sparkle(around: head.position, count: count)
    }
}

/// Para meterla en SwiftUI. El cerebro guarda la vista y le habla directamente,
/// sin pasar por SwiftUI (que redibujaría el notch entero en cada parpadeo).
struct MascotView: NSViewRepresentable {
    let brain: MascotBrain
    let hasCharacter: Bool

    func makeNSView(context: Context) -> MascotCanvas {
        let view: MascotCanvas & MascotFace = hasCharacter ? CharacterLayerView(frame: .zero) : MascotLayerView(frame: .zero)
        brain.register(view)
        return view
    }

    func updateNSView(_ nsView: MascotCanvas, context: Context) {}
}
