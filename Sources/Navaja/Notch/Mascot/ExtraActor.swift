import AppKit
import QuartzCore

/// Otro personaje de paso por el notch: un amigo del desfile o un rival.
@MainActor
struct ExtraActor {
    let layer = CALayer()
    let character: CharacterSprite
    private let scale: CGFloat

    /// `character`, ya ajustado a su tamaño. Entra por la izquierda, mirando a la derecha.
    init(_ character: CharacterSprite, scale: CGFloat) {
        self.character = character
        self.scale = scale
        CATransaction.withoutAnimation {
            layer.contentsGravity = .resizeAspect
            layer.contentsScale = scale
            layer.anchorPoint = CGPoint(x: 0.5, y: 0)
            if character.mirrors { layer.transform = CATransform3DMakeScale(-1, 1, 1) }
        }
        run(.idle)
    }

    func run(_ action: SpriteAction, once: Bool = false) {
        let frames = character.actions[action] ?? character.idle
        CATransaction.withoutAnimation {
            layer.bounds = CGRect(x: 0, y: 0, width: frames.size.width / scale, height: frames.size.height / scale)
            layer.contents = frames.images[once ? frames.images.count - 1 : 0]
        }
        layer.removeAnimation(forKey: "frames")
        layer.add(frames.animation(once: once), forKey: "frames")
    }
}
