import QuartzCore

extension SpriteFrames {
    func animation(once: Bool = false) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: "contents")
        animation.values = images
        animation.calculationMode = .discrete
        animation.duration = duration
        animation.repeatCount = once ? 1 : .infinity
        return animation
    }
}
