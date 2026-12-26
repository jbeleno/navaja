import CoreGraphics
import Foundation
import ImageIO

/// De un fichero (GIF o la hoja de Petdex) a los fotogramas del personaje.
///
/// De un GIF se queda un fotograma de cada ~80 ms (traen hasta 33 por
/// segundo): se ve igual de vivo y el servidor de ventanas redibuja el notch
/// menos veces.
enum SpriteDecoder {
    /// Alto máximo en memoria: el notch pinta 60 píxeles como mucho.
    private static let maxHeight = 160
    private static let maxFrames = 90
    /// La hoja de Petdex: 8 columnas de 192 × 208. Aquí se guarda a la mitad.
    private static let columns = 8
    private static let cell = CGSize(width: 96, height: 104)

    // MARK: - GIF

    static func gif(_ data: Data, mirrors: Bool) -> CharacterSprite? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }
        let total = (0..<count).reduce(0) { $0 + max(delay(source, $1), 0.02) }
        let step = max(1, Int((0.08 / (total / Double(count))).rounded()), Int((Double(count) / Double(maxFrames)).rounded(.up)))
        let images = stride(from: 0, to: count, by: step).compactMap { index in
            CGImageSourceCreateImageAtIndex(source, index, nil).flatMap(shrunk)
        }
        guard let first = images.first, let frames = cropped(images, duration: max(total, 0.2)) else { return nil }
        return CharacterSprite(idle: frames, mirrors: mirrors, isOpaque: isOpaque(first))
    }

    private static func delay(_ source: CGImageSource, _ index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        return (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double) ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double) ?? 0.1
    }

    private static func shrunk(_ image: CGImage) -> CGImage? {
        guard image.height > maxHeight else { return image }
        let size = CGSize(width: max(image.width * maxHeight / image.height, 1), height: maxHeight)
        return CGImage.drawing(size) { $0.draw(image, in: CGRect(origin: .zero, size: size)) }
    }

    // MARK: - Hoja de Petdex

    /// Las filas que se usan, a la mitad de tamaño y en PNG: de ~2 MB a ~400 KB.
    static func compactSheet(_ data: Data) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let cellHeight = CGFloat(sheet.width / columns) * cell.height / cell.width
        let rows = SpriteAction.allCases.count
        guard CGFloat(sheet.height) >= cellHeight * CGFloat(rows) - 1,
              let used = sheet.cropping(to: CGRect(x: 0, y: 0, width: CGFloat(sheet.width), height: cellHeight * CGFloat(rows))) else { return nil }
        let size = CGSize(width: cell.width * CGFloat(columns), height: cell.height * CGFloat(rows))
        guard let small = CGImage.drawing(size, { $0.draw(used, in: CGRect(origin: .zero, size: size)) }) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.png" as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, small, nil)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }

    static func sheet(_ data: Data) -> CharacterSprite? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        var actions: [SpriteAction: SpriteFrames] = [:]
        for action in SpriteAction.allCases {
            let cells = (0..<action.frameCount).compactMap { column in
                sheet.cropping(to: CGRect(x: CGFloat(column) * cell.width, y: CGFloat(action.rawValue) * cell.height, width: cell.width, height: cell.height))
            }.filter { visibleBounds($0) != nil }
            actions[action] = cropped(cells, duration: action.duration * Double(cells.count) / Double(action.frameCount))
        }
        guard let idle = actions.removeValue(forKey: .idle) else { return nil }
        return CharacterSprite(idle: idle, actions: actions)
    }

    // MARK: - Recorte

    /// El mismo recorte para todos los fotogramas, para que no tiemble. Cada
    /// uno con su mapa de bits: `cropping(to:)` a secas mantiene en memoria la
    /// imagen entera.
    private static func cropped(_ images: [CGImage], duration: Double) -> SpriteFrames? {
        let boxes = images.compactMap(visibleBounds)
        guard let first = boxes.first else { return nil }
        let box = boxes.dropFirst().reduce(first) { $0.union($1) }
        let result = images.compactMap { image in
            image.cropping(to: box).flatMap { part in
                CGImage.drawing(box.size) { $0.draw(part, in: CGRect(origin: .zero, size: box.size)) }
            }
        }
        return result.isEmpty ? nil : SpriteFrames(images: result, duration: duration)
    }

    /// El rectángulo con píxeles visibles (en coordenadas de la imagen, origen arriba).
    private static func visibleBounds(_ image: CGImage) -> CGRect? {
        let width = image.width, height = image.height
        guard let pixels = alpha(of: image) else { return nil }
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where pixels[y * width + x] > 12 {
                minX = min(minX, x); maxX = max(maxX, x)
                minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }
        return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    }

    private static func isOpaque(_ image: CGImage) -> Bool {
        alpha(of: image)?.allSatisfy { $0 > 250 } ?? false
    }

    /// Solo la transparencia, un byte por píxel, con la fila 0 arriba.
    private static func alpha(of image: CGImage) -> [UInt8]? {
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        return drawn ? pixels : nil
    }
}
