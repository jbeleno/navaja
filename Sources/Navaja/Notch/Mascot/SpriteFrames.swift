import CoreGraphics

/// Las acciones que traen los personajes de Petdex, por fila de su hoja.
enum SpriteAction: Int, CaseIterable {
    case idle, runRight, runLeft, wave, jump, fail

    var frameCount: Int { [6, 8, 8, 4, 5, 8][rawValue] }
    var duration: Double { [1.1, 0.72, 0.72, 0.7, 0.84, 1.22][rawValue] }
}

/// Los fotogramas de una animación, recortados al personaje.
struct SpriteFrames {
    let images: [CGImage]
    /// Lo que dura una vuelta de la animación.
    let duration: CFTimeInterval

    var size: CGSize { CGSize(width: images[0].width, height: images[0].height) }
}

/// Un personaje listo para animar: en reposo y, si los trae, sus otras acciones.
struct CharacterSprite {
    let idle: SpriteFrames
    var actions: [SpriteAction: SpriteFrames] = [:]
    /// Mira de lado (los Pokémon, a la izquierda) y se le da la vuelta para
    /// que mire al otro. Los demás están dibujados de frente.
    var mirrors = false
    /// Un trozo de vídeo sin transparencia: esquinas redondeadas y sin borde.
    var isOpaque = false

    /// Los fotogramas al tamaño exacto en píxeles con que se pintan, con un
    /// borde claro fino para que los oscuros se distingan sobre el negro.
    /// Escalar en vivo los dejaba dentados, sobre todo en pantallas sin Retina.
    func fitted(height: CGFloat, maxWidth: CGFloat, scale: CGFloat) -> CharacterSprite {
        let limit = CGSize(width: maxWidth * scale - 2, height: height * scale - 2)
        let factor = min(limit.height / idle.size.height, limit.width / idle.size.width)
        // Todas a la misma escala que en reposo, para que no cambie de tamaño
        // al correr o saltar; solo se encoge la que no cabría.
        func fit(_ frames: SpriteFrames) -> SpriteFrames {
            let factor = min(factor, limit.height / frames.size.height, limit.width * 1.3 / frames.size.width)
            return frames.scaled(by: factor, scale: scale, isOpaque: isOpaque)
        }
        return CharacterSprite(idle: fit(idle), actions: actions.mapValues(fit), mirrors: mirrors, isOpaque: isOpaque)
    }
}

private extension SpriteFrames {
    func scaled(by factor: CGFloat, scale: CGFloat, isOpaque: Bool) -> SpriteFrames {
        let target = CGSize(width: max((size.width * factor).rounded(), 1), height: max((size.height * factor).rounded(), 1))
        // Sin Retina el borde mide el doble a la vista: más tenue.
        let edge = scale >= 2 ? 0.36 : 0.18
        let fitted = images.compactMap {
            isOpaque ? Self.rounded($0, size: target, radius: 5 * scale) : Self.outlined($0, size: target, edgeAlpha: edge)
        }
        return fitted.count == images.count ? SpriteFrames(images: fitted, duration: duration) : self
    }

    static func rounded(_ image: CGImage, size: CGSize, radius: CGFloat) -> CGImage? {
        let rect = CGRect(origin: .zero, size: size)
        let corner = min(radius, size.width / 2, size.height / 2)
        return CGImage.drawing(size) {
            $0.addPath(CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil))
            $0.clip()
            $0.draw(image, in: rect)
        }
    }

    static func outlined(_ image: CGImage, size: CGSize, edgeAlpha: CGFloat) -> CGImage? {
        let inner = CGRect(origin: .zero, size: size)
        let full = CGRect(x: 0, y: 0, width: size.width + 2, height: size.height + 2)
        guard let small = CGImage.drawing(size, { $0.draw(image, in: inner) }),
              let white = CGImage.drawing(size, {
                  $0.draw(small, in: inner)
                  $0.setBlendMode(.sourceIn)
                  $0.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
                  $0.fill(inner)
              }),
              let edge = CGImage.drawing(full.size, { context in
                  for x in 0...2 { for y in 0...2 { context.draw(white, in: inner.offsetBy(dx: CGFloat(x), dy: CGFloat(y))) } }
              }) else { return nil }
        return CGImage.drawing(full.size) {
            $0.setAlpha(edgeAlpha)
            $0.draw(edge, in: full)
            $0.setAlpha(1)
            $0.draw(small, in: inner.offsetBy(dx: 1, dy: 1))
        }
    }
}

extension CGImage {
    /// Una imagen nueva con su propio mapa de bits.
    static func drawing(_ size: CGSize, _ body: (CGContext) -> Void) -> CGImage? {
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                                      bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        body(context)
        return context.makeImage()
    }
}
