import AppKit

/// Estado del editor: la imagen actual, la selección de recorte, el modo
/// Color y las acciones sobre ella (recortar, copiar, guardar, OCR).
@MainActor
final class CaptureEditorModel: ObservableObject {
    @Published private(set) var image: NSImage
    /// Rectángulo a recortar en coordenadas 0…1 de la imagen, origen arriba a la izquierda.
    @Published var selection: CGRect?
    /// Modo Color: pasar el ratón enseña la lupa y un clic copia el color.
    @Published var isPickingColor = false
    @Published var lastPicked: PickedColor?
    @Published private(set) var isReadingText = false
    private let original: NSImage
    private let recognizeText: @Sendable (CGImage) -> String
    private var cachedSampler: PixelSampler?

    /// Para leer píxeles; se rehace si la imagen cambia (recorte, deshacer).
    var sampler: PixelSampler? {
        if cachedSampler == nil, let cgImage { cachedSampler = PixelSampler(image: cgImage) }
        return cachedSampler
    }

    init(image: NSImage, recognizeText: @escaping @Sendable (CGImage) -> String = { (try? TextRecognizer.recognize(in: $0)) ?? "" }) {
        self.recognizeText = recognizeText
        self.image = image
        self.original = image
    }

    var isModified: Bool { image !== original }

    var pixelSize: CGSize {
        guard let rep = image.representations.first else { return image.size }
        return CGSize(width: rep.pixelsWide, height: rep.pixelsHigh)
    }

    /// Tamaño en píxeles de la selección, para mostrarlo mientras arrastras.
    var selectionPixelSize: CGSize? {
        selection.map { CGSize(width: ($0.width * pixelSize.width).rounded(), height: ($0.height * pixelSize.height).rounded()) }
    }

    /// Aplica el recorte. No copia: eso lo decides tú con Copiar.
    func applyCrop() {
        guard let selection, let cgImage = cgImage else { return }
        let pixels = CGRect(
            x: selection.minX * CGFloat(cgImage.width),
            y: selection.minY * CGFloat(cgImage.height),
            width: selection.width * CGFloat(cgImage.width),
            height: selection.height * CGFloat(cgImage.height)
        ).integral
        guard pixels.width >= 2, pixels.height >= 2, let cropped = cgImage.cropping(to: pixels) else { return }
        let scale = CGFloat(cgImage.width) / max(image.size.width, 1)
        image = NSImage(cgImage: cropped, size: NSSize(width: pixels.width / scale, height: pixels.height / scale))
        cachedSampler = nil
        self.selection = nil
    }

    func reset() {
        image = original
        cachedSampler = nil
        selection = nil
    }

    func copy() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if let png = pngData {
            pasteboard.setData(png, forType: .png)
        } else {
            pasteboard.writeObjects([image])
        }
    }

    /// Guarda un PNG en el Escritorio con el mismo formato de nombre que macOS.
    func saveToDesktop() -> Bool {
        guard let png = pngData else { return false }
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'a las' HH.mm.ss"
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
        let url = desktop.appendingPathComponent("Captura \(formatter.string(from: Date())).png")
        return (try? png.write(to: url, options: .atomic)) != nil
    }

    /// Copia el texto de la imagen y dice cómo fue.
    func copyText(to pasteboard: NSPasteboard = .general) async -> String {
        guard let cgImage else { return "No encontré texto" }
        isReadingText = true
        defer { isReadingText = false }
        return switch await TextRecognizer.copyText(to: pasteboard, reading: { [recognizeText] in recognizeText(cgImage) }) {
        case .copied: "Texto copiado"
        case .nothingFound: "No encontré texto"
        case .clipboardTaken: "Copiaste otra cosa mientras leía · ⌘T otra vez"
        case .replaced: ""
        }
    }

    private var cgImage: CGImage? {
        image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    var pngData: Data? {
        guard let cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        // Los puntos por pulgada: sin ellos se pega al doble de tamaño.
        rep.size = image.size
        return rep.representation(using: .png, properties: [:])
    }
}
