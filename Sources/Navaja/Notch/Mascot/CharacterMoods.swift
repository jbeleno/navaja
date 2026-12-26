import AppKit
import QuartzCore

/// Lo que el cerebro le pide: se gira hacia el ratón, bota con la música,
/// duerme (animación parada y zetas), toma café y reacciona a los avisos.
extension CharacterLayerView: MascotFace {
    func show(mood newMood: MascotMood, reaction newReaction: MascotReaction?, animated: Bool) {
        let previousReaction = reaction
        let slept = mood == .sleeping
        mood = newMood
        reaction = newReaction
        if slept != (newMood == .sleeping), !isBusy { runIdle() }
        // Cansado: la animación va a medio gas.
        if sprite.speed != (newMood == .tired ? 0.55 : 1) { sprite.speed = newMood == .tired ? 0.55 : 1 }
        CATransaction.animating(animated ? 0.25 : 0) {
            cup.opacity = newMood == .coffee && newReaction == nil ? 1 : 0
            sweat.opacity = newMood == .hot || newReaction == .scared ? 1 : 0
        }
        guard let newReaction, newReaction != previousReaction else { return }
        switch newReaction {
        case .hello, .wink: play(.wave)
        case .joy, .love, .giggle, .celebrate: play(.jump)
        case .scared, .surprised: play(.fail)
        case .zap, .yawn: break
        }
        let top = CGPoint(x: body.position.x + body.bounds.width * 0.3, y: Self.floor + body.bounds.height - 4)
        switch newReaction {
        case .hello: float("!", color: NSColor.white.cgColor, from: top, size: 9, rise: 6)
        case .giggle: float("♥", color: Self.heartColor, from: top, size: 8)
        case .love:
            float("♥", color: Self.heartColor, from: top, size: 9)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self else { return }
                self.float("♥", color: Self.heartColor, from: CGPoint(x: top.x - 6, y: top.y - 3), size: 7)
            }
        case .wink: float("✦", color: Self.sparkleColor, from: top, size: 8)
        case .joy: float("♪", color: NSColor.white.cgColor, from: top, size: 8)
        case .surprised: float("!", color: Self.sparkleColor, from: top, size: 10, rise: 5)
        case .scared: float("!!", color: Self.heartColor, from: top, size: 9, rise: 5)
        case .zap: float("⚡", color: Self.sparkleColor, from: top, size: 9)
        case .yawn: float("z", color: NSColor.white.withAlphaComponent(0.85).cgColor, from: top, size: 7)
        case .celebrate: break
        }
    }

    /// Se gira hacia el ratón si está claramente a un lado; si no, mira al notch.
    func follow(_ point: NSPoint) -> Bool {
        guard let frame = screenFrame(of: body.frame) else { return false }
        if !isBusy {
            let dx = point.x - frame.midX
            face(abs(dx) < 60 ? restingFacing : (dx > 0 ? -1 : 1))
        }
        return frame.insetBy(dx: -3, dy: -3).contains(point)
    }

    var blinks: Bool { false }
    func blink() {}
    func straighten() {}

    func beat(_ strength: Double) {
        guard !isBusy else { return }
        body.add(Self.beatAnimation(strength: strength), forKey: "beat")
        if strength > 0.35 || Bool.random() {
            let x = side == .right ? body.position.x - body.bounds.width / 2 - 2 : body.position.x + body.bounds.width / 2 + 2
            float("♪", color: NSColor.white.cgColor, from: CGPoint(x: x, y: Self.floor + body.bounds.height * 0.6))
        }
    }

    func hop(height: CGFloat) { body.add(Self.hopAnimation(height: height), forKey: "hop") }
    func shake() { body.add(Self.shakeAnimation(), forKey: "shake") }

    func sip() {
        guard !isBusy else { return }
        let lift = CAKeyframeAnimation(keyPath: "transform.translation.y")
        lift.values = [0, 6, 6, 0]
        lift.keyTimes = [0, 0.3, 0.7, 1]
        lift.duration = 1.1
        cup.add(lift, forKey: "sip")
        body.add(Self.hopAnimation(height: 1.5), forKey: "sip")
        float("~", color: NSColor.white.withAlphaComponent(0.7).cgColor, from: CGPoint(x: cup.position.x, y: cup.position.y + 8), size: 7)
    }

    func snore() {
        let x = side == .right ? body.position.x - body.bounds.width / 2 : body.position.x + body.bounds.width / 2
        float("z", color: NSColor.white.withAlphaComponent(0.85).cgColor, from: CGPoint(x: x, y: Self.floor + body.bounds.height - 6), size: 7)
    }

    func sparkle(count: Int) {
        sparkle(around: CGPoint(x: body.position.x, y: Self.floor + body.bounds.height / 2), count: count,
                spread: CGSize(width: body.bounds.width / 2 + 5, height: body.bounds.height / 2))
    }
}
