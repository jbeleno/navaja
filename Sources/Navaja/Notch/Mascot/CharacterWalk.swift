import AppKit
import QuartzCore

/// El paseo por detrás de la cámara y el desfile con sus amigos.
extension CharacterLayerView {
    /// Cruza al otro lado.
    func walk(to target: Side, duration: TimeInterval) {
        guard !isBusy, target != side else { return }
        let id = UUID()
        walk = id
        let fromX = body.presentation()?.position.x ?? body.position.x
        let toX = spot(target)
        face(toX > fromX ? -1 : 1)
        if let frames = character?.actions[toX > fromX ? .runRight : .runLeft] { run(frames) }
        cup.opacity = 0
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        // También salta si el paseo se cortó: entonces ya está en casa.
        CATransaction.setCompletionBlock { [weak self] in
            if self?.walk == id { self?.arrive(at: target) }
        }
        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = fromX
        move.toValue = toX
        move.duration = duration
        move.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0, 0.7, 1)
        body.position.x = toX
        body.add(move, forKey: "walk")
        body.add(Self.steps(for: duration), forKey: "steps")
        CATransaction.commit()
    }

    private func arrive(at target: Side) {
        walk = nil
        side = target
        runIdle()
        face(restingFacing)
        placeCup()
        if mood == .coffee { CATransaction.animating(0.25) { cup.opacity = 1 } }
    }

    /// De vuelta a su sitio de golpe (empieza la música y el ala izquierda es de la carátula).
    func returnHome() {
        guard side != .right || walk != nil || fight != nil else { return }
        fight = nil
        body.removeAnimation(forKey: "walk")
        body.removeAnimation(forKey: "steps")
        walk = nil
        side = .right
        CATransaction.withoutAnimation {
            body.position = CGPoint(x: spot(.right), y: Self.floor)
            body.opacity = 0
        }
        CATransaction.animating(0.3) { body.opacity = 1 }
        runIdle()
        face(restingFacing)
        placeCup()
    }

    /// El desfile: él ya está en el ala izquierda; se da la vuelta y vuelve a
    /// casa mientras sus amigos salen detrás de él por la izquierda y cruzan
    /// el notch entero hasta desaparecer por la derecha. Devuelve lo que dura.
    func lead(friends: [CharacterSprite], speed: CGFloat, friendHeight: CGFloat) -> TimeInterval {
        let home = (spot(.right) - (body.presentation()?.position.x ?? body.position.x)) / speed
        walk(to: .right, duration: TimeInterval(home))
        var total = TimeInterval(home)
        for (index, friend) in friends.enumerated() {
            let delay = 0.9 * Double(index + 1)
            total = max(total, delay + march(friend, height: friendHeight, speed: speed, delay: delay))
        }
        return total
    }

    /// Un amigo de paso: aparece en el borde izquierdo, cruza y se desvanece a la derecha.
    private func march(_ original: CharacterSprite, height: CGFloat, speed: CGFloat, delay: TimeInterval) -> TimeInterval {
        let character = original.fitted(height: fittingHeight(height), maxWidth: 40, scale: scale)
        let frames = character.actions[.runRight] ?? character.idle
        let friend = ExtraActor(character, scale: scale).layer
        friend.contents = frames.images[0]
        friend.bounds.size = CGSize(width: frames.size.width / scale, height: frames.size.height / scale)
        let width = friend.bounds.width
        let start = bounds.minX + 6 + width / 2
        let end = bounds.maxX - width / 2 - 2
        friend.position = CGPoint(x: end, y: Self.floor)
        friend.opacity = 0
        layer?.insertSublayer(friend, below: body)
        let duration = TimeInterval((end - start) / speed)

        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = start
        move.toValue = end
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, 0.06, 0.93, 1]
        remove(friend, after: [frames.animation(), move, Self.steps(for: duration), fade], duration: duration, delay: delay)
        return duration
    }

    /// Un vaivén pequeño mientras avanza.
    private static func steps(for duration: TimeInterval) -> CAAnimation {
        let steps = CAKeyframeAnimation(keyPath: "transform.translation.y")
        steps.values = [0, 1.4, 0]
        steps.duration = 0.32
        steps.repeatCount = Float(duration / 0.32)
        steps.isAdditive = true
        return steps
    }
}
