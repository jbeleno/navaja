import AppKit
import QuartzCore

/// Subir de nivel y cambiar de forma con la animación de los juegos: silueta
/// blanca que alterna entre las dos formas, cada vez más rápido, y un destello.
extension CharacterLayerView {
    func levelUp(_ level: Int) {
        float("Nv. \(level)", color: Self.sparkleColor, from: CGPoint(x: body.position.x, y: Self.floor + body.bounds.height - 2), size: 7, rise: 7)
        sparkle(count: 2)
    }

    /// La animación de los juegos (~4,5 s): se pone blanco, cambia de forma
    /// cada vez más rápido, destello y la forma nueva a color. Vuelve al terminar,
    /// también si la vista ya no está en pantalla.
    func evolve(to next: CharacterSprite, height: CGFloat) async {
        guard let old = character?.idle.images.first, !isBusy, !Motion.isReduced() else {
            setSprite(next, height: height)
            return
        }
        let new = next.fitted(height: fittingHeight(height), maxWidth: Self.maxWidth, scale: scale).idle.images[0]
        runIdle()
        evolving = true
        sprite.removeAnimation(forKey: "idle")
        let start = CACurrentMediaTime()
        CATransaction.withoutAnimation {
            oldShape.mask?.contents = old
            newShape.mask?.contents = new
            oldShape.opacity = 1
            newShape.opacity = 0
        }
        let whiten = CABasicAnimation(keyPath: "opacity")
        whiten.fromValue = 0
        whiten.toValue = 1
        whiten.duration = 0.6
        oldShape.add(whiten, forKey: "whiten")
        // Cambia de forma en estos instantes, cada vez más seguidos; empieza por la nueva.
        let switches: [Double] = [0, 0.55, 1.0, 1.35, 1.65, 1.9, 2.1, 2.26, 2.4, 2.52, 2.62, 2.7, 2.78]
        let total = 2.9
        for (shape, showsOnEven) in [(newShape, true), (oldShape, false)] {
            let morph = CAKeyframeAnimation(keyPath: "opacity")
            // En modo discreto, keyTimes lleva un valor más que values (el final).
            morph.values = switches.indices.map { $0.isMultiple(of: 2) == showsOnEven ? 1 : 0 }
            morph.keyTimes = (switches + [total]).map { NSNumber(value: $0 / total) }
            morph.calculationMode = .discrete
            morph.duration = total
            morph.beginTime = start + 0.7
            morph.fillMode = .forwards
            morph.isRemovedOnCompletion = false
            shape.add(morph, forKey: "morph")
        }
        let pulse = CAKeyframeAnimation(keyPath: "transform.scale")
        pulse.values = [1, 1.12, 0.94, 1.08, 1]
        pulse.duration = total
        pulse.beginTime = start + 0.7
        body.add(pulse, forKey: "pulse")

        // Ya en blanco, el sprite a color se esconde: si no, asoma bajo la silueta nueva.
        try? await Task.sleep(for: .seconds(0.65))
        CATransaction.withoutAnimation { sprite.opacity = 0 }
        try? await Task.sleep(for: .seconds(0.05 + total))

        flash()
        sparkle(count: 6)
        CATransaction.withoutAnimation {
            for shape in [oldShape, newShape] {
                shape.removeAnimation(forKey: "morph")
                shape.opacity = 0
            }
        }
        evolving = false
        setSprite(next, height: height)
        CATransaction.withoutAnimation { sprite.opacity = 1 }
        // La forma nueva sale del blanco.
        let reveal = CABasicAnimation(keyPath: "opacity")
        reveal.fromValue = 1
        reveal.toValue = 0
        reveal.duration = 0.8
        newShape.add(reveal, forKey: "reveal")
        hop(height: 4)
        try? await Task.sleep(for: .seconds(0.8))
    }

    /// Uno nuevo (el de la hora): destello, aparece y da un saltito.
    func appear(_ next: CharacterSprite, height: CGFloat) {
        guard !Motion.isReduced() else { return setSprite(next, height: height) }
        flash()
        setSprite(next, height: height)
        CATransaction.withoutAnimation { body.opacity = 0 }
        CATransaction.animating(0.35) { body.opacity = 1 }
        hop(height: 4)
        sparkle(count: 4)
    }

    /// Un círculo de luz que crece y se apaga.
    func flash(at center: CGPoint? = nil, size: CGFloat = 52, duration: TimeInterval = 0.55) {
        let glow = CAShapeLayer()
        glow.path = CGPath(ellipseIn: CGRect(x: -size / 2, y: -size / 2, width: size, height: size), transform: nil)
        glow.fillColor = NSColor.white.cgColor
        glow.position = center ?? CGPoint(x: body.position.x, y: Self.floor + body.bounds.height / 2)
        glow.opacity = 0
        layer?.addSublayer(glow)
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.08
        grow.toValue = 1
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0.95, 0.6, 0]
        remove(glow, after: [grow, fade], duration: duration)
    }
}
