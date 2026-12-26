import AppKit
import QuartzCore

/// La pelea: un rival entra por el ala izquierda, los dos se lanzan contra el
/// otro detrás de la cámara y saltan chispas por los dos lados; salen
/// despedidos, vuelven a chocar y uno acaba fuera.
extension CharacterLayerView {
    /// Vuelve al terminar (o si algo la corta: música, cambio de personaje…).
    func fight(rival original: CharacterSprite, wins: Bool) async {
        guard !isBusy, side == .right, character != nil else { return }
        let id = UUID()
        fight = id
        let rival = ExtraActor(original.fitted(height: fittingHeight(30), maxWidth: 36, scale: scale), scale: scale)
        let home = spot(.right)
        let corner = max(leftSpot, bounds.minX + 10 + rival.layer.bounds.width / 2)
        CATransaction.withoutAnimation {
            rival.layer.position = CGPoint(x: corner, y: Self.floor)
            rival.layer.opacity = 0
            layer?.insertSublayer(rival.layer, below: body)
        }
        do {
            try await rounds(id, rival: rival, home: home, corner: corner, wins: wins)
        } catch {
            // Cortada: cada uno a su sitio, sin terminarla.
        }
        rival.layer.removeFromSuperlayer()
        guard fight == id else { return }
        fight = nil
        CATransaction.withoutAnimation { body.position = CGPoint(x: spot(.right), y: Self.floor) }
        refit()
        runIdle()
        placeCup()
    }

    private func rounds(_ id: UUID, rival: ExtraActor, home: CGFloat, corner: CGFloat, wins: Bool) async throws {
        CATransaction.animating(0.25) { rival.layer.opacity = 1 }
        float("!", color: Self.heartColor, from: CGPoint(x: corner + 8, y: Self.floor + 22), size: 10, rise: 5)
        rival.run(.wave)
        try await pause(0.9, id)

        for round in 1...2 {
            run(character?.actions[.runLeft] ?? character?.idle)
            rival.run(.runRight)
            slide(body, to: bounds.midX + 11, duration: 0.3, timing: .easeIn)
            slide(rival.layer, to: bounds.midX - 11, duration: 0.3, timing: .easeIn)
            try await pause(0.28, id)
            run(character?.actions[.jump] ?? character?.idle)
            rival.run(.jump)
            for hit in 0..<(round == 1 ? 4 : 6) {
                impact(hit)
                body.add(Self.shakeAnimation(), forKey: "shake")
                rival.layer.add(Self.shakeAnimation(), forKey: "shake")
                try await pause(0.2, id)
            }
            guard round == 1 else { break }
            runIdle()
            rival.run(.idle)
            slide(body, to: home, duration: 0.22, timing: .easeOut)
            slide(rival.layer, to: corner, duration: 0.22, timing: .easeOut)
            try await pause(0.65, id)
        }

        flash(at: CGPoint(x: bounds.midX, y: bounds.midY), size: 46, duration: 0.4)
        slide(body, to: home, duration: 0.25, timing: .easeOut)
        slide(rival.layer, to: corner, duration: 0.25, timing: .easeOut)
        run(character?.actions[wins ? .jump : .fail] ?? character?.idle)
        rival.run(wins ? .fail : .jump)
        let loser = wins ? rival.layer : body
        loser.add(Self.knockOut(toward: wins ? 1 : -1), forKey: "ko")
        try await pause(0.3, id)
        if wins { sparkle(count: 5) }
        try await pause(0.9, id)
        CATransaction.animating(0.3) { rival.layer.opacity = 0 }
        try await pause(0.25, id)
        // En el hueco que deja: encima le taparía la cara.
        if wins { float("¡KO!", color: Self.sparkleColor, from: CGPoint(x: leftSpot + 4, y: bounds.midY - 3), size: 10, rise: 5) }
        try await pause(1, id)
    }

    /// Un golpe: destello en el centro y chispas a los lados de la cámara, por turnos.
    private func impact(_ index: Int) {
        let side = index.isMultiple(of: 2) ? bounds.minX + NotchGeometry.mascotWing - 6 : bounds.maxX - NotchGeometry.mascotWing + 6
        let point = CGPoint(x: side, y: bounds.midY + .random(in: -6...6))
        flash(at: point, size: 20, duration: 0.22)
        flash(at: CGPoint(x: bounds.midX, y: bounds.midY), size: 26, duration: 0.22)
        sparkle(around: point, count: 3, spread: CGSize(width: 9, height: 8))
    }

    private func run(_ frames: SpriteFrames?) {
        if let frames { run(frames) }
    }

    private func pause(_ seconds: TimeInterval, _ id: UUID) async throws {
        try await Task.sleep(for: .seconds(seconds))
        guard fight == id else { throw CancellationError() }
    }

    private func slide(_ sublayer: CALayer, to x: CGFloat, duration: TimeInterval, timing: CAMediaTimingFunctionName) {
        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = sublayer.presentation()?.position.x ?? sublayer.position.x
        move.toValue = x
        move.duration = duration
        move.timingFunction = CAMediaTimingFunction(name: timing)
        CATransaction.withoutAnimation { sublayer.position.x = x }
        sublayer.add(move, forKey: "slide")
    }

    /// Sale volando hacia atrás, girando, y cae de pie.
    private static func knockOut(toward direction: CGFloat) -> CAAnimation {
        let spin = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        spin.values = [0, direction * 0.9, direction * 0.35, 0]
        let fly = CAKeyframeAnimation(keyPath: "transform.translation.y")
        fly.values = [0, 7, 0, 2, 0]
        for animation in [spin, fly] { animation.isAdditive = true }
        let group = CAAnimationGroup()
        group.animations = [spin, fly]
        group.duration = 0.55
        return group
    }
}
