import AppKit
import QuartzCore

/// El personaje del notch: su sprite animado de pie sobre el borde de abajo.
///
/// Vive en el ala derecha. De paseo cruza por detrás de la cámara (esa franja
/// no tiene píxeles: desaparece y sale por el otro lado) hasta el ala
/// izquierda, y vuelve. Aquí está su dibujo; lo que hace, en `CharacterMoods`,
/// `CharacterWalk`, `CharacterEvolution` y `CharacterFight`.
final class CharacterLayerView: MascotCanvas {
    enum Side { case left, right }

    let body = CALayer()
    let sprite = CALayer()
    /// Para evolucionar: la forma vieja y la nueva en blanco (capas blancas
    /// recortadas por la imagen), que se encienden por turnos.
    let oldShape = CALayer()
    let newShape = CALayer()
    let cup = CAShapeLayer()
    let sweat = CAShapeLayer()
    /// Tal como vienen, y ya ajustados al tamaño y a la pantalla de esta vista.
    private var source: (sprite: CharacterSprite, height: CGFloat)?
    private(set) var character: CharacterSprite?
    private var fittedFor: (height: CGFloat, scale: CGFloat) = (0, 0)
    var side = Side.right
    /// 1 = mira a la izquierda, como viene el sprite; -1 = a la derecha.
    private var facing: CGFloat = 1
    /// El paseo en curso; volver a casa lo corta.
    var walk: UUID?
    var evolving = false
    /// La pelea en curso; volver a casa la corta.
    var fight: UUID?
    var isBusy: Bool { walk != nil || evolving || fight != nil }
    private var playing: UUID?
    var mood = MascotMood.happy
    var reaction: MascotReaction?

    /// Pegado al borde de abajo del notch.
    static let floor: CGFloat = 1
    static let maxWidth: CGFloat = 44

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var interactiveFrame: CGRect { body.frame }

    override func layout() {
        super.layout()
        refit()
        guard walk == nil, fight == nil else { return }
        CATransaction.withoutAnimation { body.position = CGPoint(x: spot(side), y: Self.floor) }
        placeCup()
    }

    private func build() {
        body.anchorPoint = CGPoint(x: 0.5, y: 0)
        body.bounds = CGRect(x: 0, y: 0, width: 24, height: 24)
        layer?.addSublayer(body)
        sprite.contentsGravity = .resizeAspect
        body.addSublayer(sprite)
        for shape in [oldShape, newShape] {
            shape.backgroundColor = NSColor.white.cgColor
            shape.opacity = 0
            let mask = CALayer()
            mask.contentsGravity = .resizeAspect
            shape.mask = mask
            body.addSublayer(shape)
        }

        sweat.path = MascotPaths.drop
        sweat.fillColor = Self.sweatColor
        sweat.opacity = 0
        body.addSublayer(sweat)

        cup.path = MascotPaths.cup
        cup.fillColor = nil
        cup.strokeColor = NSColor.white.cgColor
        cup.lineWidth = 1.1
        cup.opacity = 0
        layer?.addSublayer(cup)
    }

    /// Centrado en su ala; los anchos (Charizard, Gyarados), un poco hacia
    /// dentro para no salirse por la esquina redondeada.
    func spot(_ side: Side) -> CGFloat {
        let half = body.bounds.width / 2
        let center = side == .right ? min(rightSpot, bounds.maxX - half - 3) : max(leftSpot, bounds.minX + 12 + half)
        // El borde, en un píxel entero: a medias se vería borroso.
        return ((center - half) * scale).rounded() / scale + half
    }

    /// La taza, del lado del notch para no salirse del ala.
    func placeCup() {
        let x = side == .right ? body.position.x - body.bounds.width / 2 - 5 : body.position.x + body.bounds.width / 2 + 5
        CATransaction.withoutAnimation { cup.position = CGPoint(x: x, y: Self.floor + 2) }
    }

    // MARK: - Sprite

    var scale: CGFloat { window?.backingScaleFactor ?? 2 }

    /// Que quepa: en un monitor la barra de menús es más baja que el notch.
    func fittingHeight(_ height: CGFloat) -> CGFloat {
        bounds.height > 0 ? min(height, bounds.height - Self.floor - 1) : height
    }

    func setSprite(_ sprite: CharacterSprite, height: CGFloat) {
        source = (sprite, height)
        fittedFor = (0, 0)
        refit()
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        refit()
    }

    /// Rehace los fotogramas solo si cambió el alto o la pantalla.
    func refit() {
        guard let source, !evolving, fight == nil else { return }
        let fit = (height: fittingHeight(source.height), scale: scale)
        guard fit != fittedFor else { return }
        fittedFor = fit
        apply(source.sprite.fitted(height: fit.height, maxWidth: Self.maxWidth, scale: fit.scale))
    }

    private func apply(_ next: CharacterSprite) {
        character = next
        let size = CGSize(width: next.idle.size.width / scale, height: next.idle.size.height / scale)
        CATransaction.withoutAnimation {
            body.bounds = CGRect(origin: .zero, size: size)
            // Con bounds y position, no frame: con el sprite girado, frame no es fiable.
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            for shape in [oldShape, newShape] {
                shape.bounds = body.bounds
                shape.position = center
                shape.mask?.bounds = body.bounds
                shape.mask?.position = center
            }
            sweat.position = CGPoint(x: size.width - 1, y: size.height - 2)
            sprite.contents = next.idle.images[0]
            if !next.mirrors { turn(1) }
            if walk == nil { body.position = CGPoint(x: spot(side), y: Self.floor) }
        }
        placeCup()
        runIdle()
    }

    /// Una animación del personaje, en bucle o una vez. La dibuja el servidor de ventanas.
    func run(_ frames: SpriteFrames, once: Bool = false) {
        playing = nil
        CATransaction.withoutAnimation {
            // De pie en el mismo sitio aunque esta acción sea más ancha o más baja.
            sprite.bounds = CGRect(x: 0, y: 0, width: frames.size.width / scale, height: frames.size.height / scale)
            sprite.position = CGPoint(x: body.bounds.width / 2, y: sprite.bounds.height / 2)
        }
        sprite.removeAnimation(forKey: "idle")
        guard frames.images.count > 1 else {
            CATransaction.withoutAnimation { sprite.contents = frames.images[0] }
            return
        }
        sprite.add(frames.animation(once: once), forKey: "idle")
    }

    func runIdle() {
        guard let character, !evolving else { return }
        guard mood != .sleeping, !Motion.isReduced() else {
            // Dormido (o con «reducir movimiento»): quieto en su primer fotograma.
            return run(SpriteFrames(images: [character.idle.images[0]], duration: 1))
        }
        run(character.idle)
    }

    /// Saluda, salta… una vez y vuelve al reposo. Los que solo traen una animación, nada.
    func play(_ action: SpriteAction) {
        guard let frames = character?.actions[action], !isBusy, mood != .sleeping, !Motion.isReduced() else { return }
        run(frames, once: true)
        let token = UUID()
        playing = token
        DispatchQueue.main.asyncAfter(deadline: .now() + frames.duration) { [weak self] in
            if self?.playing == token { self?.runIdle() }
        }
    }

    /// Hacia dónde mira: 1 = izquierda, -1 = derecha. Solo se giran los que están de lado.
    func face(_ direction: CGFloat) {
        guard character?.mirrors == true, direction != facing else { return }
        CATransaction.animating(0.14) { turn(direction) }
    }

    private func turn(_ direction: CGFloat) {
        facing = direction
        for sublayer in [sprite, oldShape, newShape] {
            sublayer.transform = CATransform3DMakeScale(direction, 1, 1)
        }
    }

    /// Hacia el notch: desde la derecha mira a la izquierda y al revés.
    var restingFacing: CGFloat { side == .right ? 1 : -1 }
}
