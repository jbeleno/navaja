import AppKit

/// Lo que siente la mascota a la larga (su estado) y lo que le pasa un
/// momento (una reacción). La cara de cada instante sale de los dos.
enum MascotMood: Equatable {
    /// Sin hacer nada: contenta, parpadea y te sigue con la mirada.
    case happy
    case dancing
    /// «Mantener despierto» activo: con su taza de café.
    case coffee
    /// Llevas un rato sin tocar el Mac.
    case sleeping
    /// El Mac se está calentando (estado térmico de macOS).
    case hot
    /// Batería baja sin cargador.
    case tired
}

enum MascotReaction: String, Equatable {
    case hello, giggle, love, wink, joy, surprised, scared, celebrate, zap, yawn

    /// Lo que dura la cara de la reacción.
    var duration: TimeInterval {
        switch self {
        case .scared: 8
        case .celebrate, .love: 2.2
        case .yawn: 1.6
        default: 1.4
        }
    }

    init?(_ kind: Toast.Kind) {
        switch kind {
        case .copied: self = .love
        case .saved: self = .wink
        case .done: self = .joy
        case .warning, .alert: self = .surprised
        case .down: self = .scared
        case .recovered, .evolved: self = .celebrate
        case .power: self = .zap
        case .awake, .brightness, .working: return nil
        }
    }
}

extension MascotReaction {
    /// El gesto con el que la acompaña el cuerpo.
    @MainActor
    func move(_ face: any MascotFace) {
        switch self {
        case .hello, .joy, .surprised: face.hop(height: 3)
        case .giggle:
            face.shake()
            face.sparkle(count: 2)
        case .love:
            face.hop(height: 3)
            face.sparkle(count: 3)
        case .celebrate:
            face.hop(height: 5)
            face.sparkle(count: 5)
        case .scared: face.shake()
        case .zap: face.sparkle(count: 2)
        case .wink, .yawn: break
        }
    }
}

/// Una cara completa: ojos, boca y extras.
struct MascotExpression: Equatable {
    enum Eye: Equatable { case open, wide, happy, closed, heart, half, squintLeft, squintRight }
    enum Mouth: Equatable { case smile, grin, ooh, flat, wavy, none }

    var leftEye: Eye
    var rightEye: Eye
    var mouth: Mouth
    var cheeks = false
    var cup = false
    var sweat = false

    static func of(mood: MascotMood, reaction: MascotReaction?) -> MascotExpression {
        if let reaction {
            switch reaction {
            case .hello: return .init(leftEye: .happy, rightEye: .happy, mouth: .grin, cheeks: true)
            case .giggle: return .init(leftEye: .squintLeft, rightEye: .squintRight, mouth: .grin, cheeks: true)
            case .love: return .init(leftEye: .heart, rightEye: .heart, mouth: .smile, cheeks: true)
            case .wink: return .init(leftEye: .open, rightEye: .happy, mouth: .smile, cheeks: true)
            case .joy, .celebrate: return .init(leftEye: .happy, rightEye: .happy, mouth: .grin, cheeks: true)
            case .surprised: return .init(leftEye: .wide, rightEye: .wide, mouth: .ooh)
            case .scared: return .init(leftEye: .wide, rightEye: .wide, mouth: .wavy, sweat: true)
            case .zap: return .init(leftEye: .wide, rightEye: .wide, mouth: .grin)
            case .yawn: return .init(leftEye: .closed, rightEye: .closed, mouth: .ooh)
            }
        }
        switch mood {
        case .happy: return .init(leftEye: .open, rightEye: .open, mouth: .smile, cheeks: true)
        case .dancing: return .init(leftEye: .happy, rightEye: .happy, mouth: .grin, cheeks: true)
        case .coffee: return .init(leftEye: .open, rightEye: .open, mouth: .smile, cup: true)
        case .sleeping: return .init(leftEye: .closed, rightEye: .closed, mouth: .none)
        case .hot: return .init(leftEye: .half, rightEye: .half, mouth: .flat, sweat: true)
        case .tired: return .init(leftEye: .half, rightEye: .half, mouth: .flat)
        }
    }
}

/// Los trazos, centrados en (0, 0) y con la y hacia arriba (Core Animation en macOS).
enum MascotPaths {
    /// Si el ojo se pinta relleno (si no, es una línea).
    static func isFilled(_ eye: MascotExpression.Eye) -> Bool {
        switch eye {
        case .open, .wide, .heart, .half: true
        default: false
        }
    }

    static func eye(_ eye: MascotExpression.Eye) -> CGPath {
        let path = CGMutablePath()
        switch eye {
        case .open:
            path.addRoundedRect(in: CGRect(x: -1.9, y: -3.2, width: 3.8, height: 6.4), cornerWidth: 1.9, cornerHeight: 1.9)
        case .wide:
            path.addEllipse(in: CGRect(x: -2.7, y: -2.7, width: 5.4, height: 5.4))
        case .happy:
            path.move(to: CGPoint(x: -2.6, y: -1))
            path.addQuadCurve(to: CGPoint(x: 2.6, y: -1), control: CGPoint(x: 0, y: 3.6))
        case .closed:
            path.move(to: CGPoint(x: -2.5, y: -1.2))
            path.addQuadCurve(to: CGPoint(x: 2.5, y: -1.2), control: CGPoint(x: 0, y: -2.6))
        case .heart:
            path.move(to: CGPoint(x: 0, y: -3))
            path.addCurve(to: CGPoint(x: -3, y: 1), control1: CGPoint(x: -1.2, y: -2), control2: CGPoint(x: -3, y: -0.8))
            path.addArc(center: CGPoint(x: -1.5, y: 1.2), radius: 1.5, startAngle: .pi, endAngle: 0, clockwise: true)
            path.addArc(center: CGPoint(x: 1.5, y: 1.2), radius: 1.5, startAngle: .pi, endAngle: 0, clockwise: true)
            path.addCurve(to: CGPoint(x: 0, y: -3), control1: CGPoint(x: 3, y: -0.8), control2: CGPoint(x: 1.2, y: -2))
            path.closeSubpath()
        case .half:
            path.addRoundedRect(in: CGRect(x: -1.9, y: -3.2, width: 3.8, height: 3.6), cornerWidth: 1.5, cornerHeight: 1.5)
        case .squintLeft:
            path.move(to: CGPoint(x: -2, y: 2.2))
            path.addLine(to: CGPoint(x: 2, y: 0))
            path.addLine(to: CGPoint(x: -2, y: -2.2))
        case .squintRight:
            path.move(to: CGPoint(x: 2, y: 2.2))
            path.addLine(to: CGPoint(x: -2, y: 0))
            path.addLine(to: CGPoint(x: 2, y: -2.2))
        }
        return path
    }

    static func isFilled(_ mouth: MascotExpression.Mouth) -> Bool { mouth == .grin }

    static func mouth(_ mouth: MascotExpression.Mouth) -> CGPath {
        let path = CGMutablePath()
        switch mouth {
        case .smile:
            path.move(to: CGPoint(x: -2.6, y: 0.8))
            path.addQuadCurve(to: CGPoint(x: 2.6, y: 0.8), control: CGPoint(x: 0, y: -2.4))
        case .grin:
            path.move(to: CGPoint(x: -3, y: 1))
            path.addLine(to: CGPoint(x: 3, y: 1))
            path.addQuadCurve(to: CGPoint(x: -3, y: 1), control: CGPoint(x: 0, y: -4.2))
            path.closeSubpath()
        case .ooh:
            path.addEllipse(in: CGRect(x: -1.4, y: -1.6, width: 2.8, height: 3.2))
        case .flat:
            path.move(to: CGPoint(x: -2.2, y: 0))
            path.addLine(to: CGPoint(x: 2.2, y: 0))
        case .wavy:
            path.move(to: CGPoint(x: -3, y: 0))
            path.addCurve(to: CGPoint(x: 0, y: 0), control1: CGPoint(x: -2, y: 1.4), control2: CGPoint(x: -1, y: -1.4))
            path.addCurve(to: CGPoint(x: 3, y: 0), control1: CGPoint(x: 1, y: 1.4), control2: CGPoint(x: 2, y: -1.4))
        case .none:
            break
        }
        return path
    }

    /// Taza de 6×5 con asa, la base en y = 0.
    static var cup: CGPath {
        let path = CGMutablePath()
        path.addRoundedRect(in: CGRect(x: -3, y: 0, width: 5, height: 5), cornerWidth: 1.2, cornerHeight: 1.2)
        path.addEllipse(in: CGRect(x: 1.4, y: 1.4, width: 2.8, height: 2.4))
        return path
    }

    /// Gota de sudor, la punta hacia arriba.
    static var drop: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 2.6))
        path.addQuadCurve(to: CGPoint(x: -1.4, y: -0.6), control: CGPoint(x: -1.4, y: 0.8))
        path.addArc(center: CGPoint(x: 0, y: -0.6), radius: 1.4, startAngle: .pi, endAngle: 0, clockwise: false)
        path.addQuadCurve(to: CGPoint(x: 0, y: 2.6), control: CGPoint(x: 1.4, y: 0.8))
        return path
    }

    /// Destello de cuatro puntas.
    static func sparkle(radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        let inner = radius * 0.28
        for index in 0..<8 {
            let angle = CGFloat(index) * .pi / 4 + .pi / 2
            let r = index.isMultiple(of: 2) ? radius : inner
            let point = CGPoint(x: cos(angle) * r, y: sin(angle) * r)
            index == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}
