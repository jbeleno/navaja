import AppKit

/// Un color elegido, en sRGB (el espacio de la web y de la mayoría de
/// diseños): las capturas de una pantalla Retina vienen en Display P3, y
/// sin convertir, el HEX no coincidiría con el CSS original.
struct PickedColor: Equatable {
    let red: Int
    let green: Int
    let blue: Int

    init(red: Int, green: Int, blue: Int) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    init?(_ color: NSColor) {
        guard let srgb = color.usingColorSpace(.sRGB) else { return nil }
        red = Int((srgb.redComponent * 255).rounded())
        green = Int((srgb.greenComponent * 255).rounded())
        blue = Int((srgb.blueComponent * 255).rounded())
    }

    var hex: String { String(format: "#%02X%02X%02X", red, green, blue) }
    var rgb: String { "rgb(\(red), \(green), \(blue))" }
    var nsColor: NSColor { NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1) }

    /// Texto oscuro o claro encima de este color, según lo claro que sea.
    var isLight: Bool { (0.299 * Double(red) + 0.587 * Double(green) + 0.114 * Double(blue)) > 150 }

    @MainActor
    func copy(asRGB: Bool) {
        let value = asRGB ? rgb : hex
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        Toast.show("\(value) copiado", kind: .copied)
    }
}

/// Lee píxeles de una imagen: su color y un trocito alrededor para la lupa.
/// Al crearse pinta la imagen una vez en un lienzo sRGB (Core Graphics hace la
/// conversión de color desde el perfil de la captura) y luego lee los bytes
/// directamente. Leer con `NSBitmapImageRep.colorAt` daba colores desviados:
/// tomaba los valores como si fueran del perfil de la pantalla del Mac.
struct PixelSampler {
    let width: Int
    let height: Int
    private let pixels: [UInt8]
    private let bytesPerRow: Int
    private let srgbImage: CGImage?

    init(image: CGImage) {
        width = image.width
        height = image.height
        bytesPerRow = width * 4
        var buffer = [UInt8](repeating: 0, count: bytesPerRow * height)
        var made: CGImage?
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        buffer.withUnsafeMutableBytes { raw in
            guard let context = CGContext(
                data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            made = context.makeImage()
        }
        pixels = buffer
        srgbImage = made
    }

    /// `point` en coordenadas 0…1 de la imagen, origen arriba a la izquierda.
    func pixel(at point: CGPoint) -> (x: Int, y: Int) {
        (min(max(Int(point.x * CGFloat(width)), 0), width - 1),
         min(max(Int(point.y * CGFloat(height)), 0), height - 1))
    }

    func color(at point: CGPoint) -> PickedColor? {
        guard width > 0, height > 0 else { return nil }
        let (x, y) = pixel(at: point)
        // El lienzo guarda la primera fila arriba, igual que nuestras coordenadas.
        let offset = y * bytesPerRow + x * 4
        return PickedColor(red: Int(pixels[offset]), green: Int(pixels[offset + 1]), blue: Int(pixels[offset + 2]))
    }

    /// Cuadrado de (2·radio+1) píxeles centrado en el punto, para ampliarlo.
    func patch(at point: CGPoint, radius: Int) -> CGImage? {
        let (x, y) = pixel(at: point)
        let side = radius * 2 + 1
        let square = CGRect(x: x - radius, y: y - radius, width: side, height: side)
        let visible = square.intersection(CGRect(x: 0, y: 0, width: width, height: height))
        guard let cropped = srgbImage?.cropping(to: visible), let space = cropped.colorSpace,
              visible != square, let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return srgbImage?.cropping(to: visible) }
        // Junto al borde, lo de fuera queda vacío: el del centro es siempre el que se copia.
        context.draw(cropped, in: CGRect(x: visible.minX - square.minX, y: square.maxY - visible.maxY, width: visible.width, height: visible.height))
        return context.makeImage()
    }
}
