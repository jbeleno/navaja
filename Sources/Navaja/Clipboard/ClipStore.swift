import AppKit
import CryptoKit
import ImageIO
import os

/// Disco del historial: `historial.json` con la lista y una carpeta
/// `imagenes/` con un PNG por imagen.
///
/// La lista es un array JSON sin más. Lo nuevo se añade como campo opcional,
/// de modo que cualquier versión de Navaja lee lo que guardó otra.
///
/// En memoria solo hay miniaturas al tamaño al que se ven: una captura
/// Retina decodificada ocupa ~25 MB y la caché vieja guardaba hasta 200.
/// Copiar una imagen lee el PNG del disco, sin decodificarlo.
@MainActor
final class ClipStore {
    /// Una imagen lista para guardar. Su nombre es el hash del contenido.
    struct EncodedImage: Sendable {
        let name: String
        let png: Data
    }

    private static let log = Logger(subsystem: "com.jesusbeleno.navaja", category: "clipboard")

    private let listURL: URL
    private let imagesURL: URL
    private var pixelSizes: [String: CGSize] = [:]
    /// Tamaños en píxeles del lado mayor: filas y tarjetas pequeñas, y la vista previa grande.
    enum ThumbnailSize: Int {
        case small = 128
        case preview = 1400
    }

    private let smallThumbnails = NSCache<NSString, NSImage>()
    private let previews = NSCache<NSString, NSImage>()

    nonisolated static var defaultRoot: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Navaja", isDirectory: true)
    }

    init(root: URL = ClipStore.defaultRoot) {
        listURL = root.appendingPathComponent("historial.json")
        imagesURL = root.appendingPathComponent("imagenes", isDirectory: true)
        try? FileManager.default.createDirectory(at: imagesURL, withIntermediateDirectories: true)
        smallThumbnails.countLimit = 300
        previews.countLimit = 3
    }

    func loadItems() -> [ClipItem] {
        guard FileManager.default.fileExists(atPath: listURL.path) else { return recoverImages() }
        guard let data = try? Data(contentsOf: listURL),
              let list = try? JSONDecoder().decode([Readable].self, from: data) else {
            setAside(keepingOriginal: false)
            return recoverImages()
        }
        // Una carpeta que no se deja mirar no está vacía: sus imágenes se quedan en la lista.
        let images = try? Set(FileManager.default.contentsOfDirectory(atPath: imagesURL.path))
        let items = list.compactMap(\.item).filter { $0.kind == .text || images?.contains($0.imageFile ?? "") != false }
        guard list.contains(where: { $0.item == nil }) else { return items }
        // Un elemento que no se entiende no se lleva los demás por delante, ni su imagen.
        setAside(keepingOriginal: true)
        let used = Set(items.compactMap(\.imageFile))
        return (items + recoverImages().filter { !used.contains($0.imageFile ?? "") }).sorted { $0.date > $1.date }
    }

    private struct Readable: Decodable {
        let item: ClipItem?
        init(from decoder: Decoder) throws { item = try? ClipItem(from: decoder) }
    }

    /// Lo que no se pudo leer se aparta en vez de pisarlo: aún se puede rescatar a mano.
    private func setAside(keepingOriginal: Bool) {
        let name = "historial-dañado-\(Int(Date().timeIntervalSince1970)).json"
        let destination = listURL.deletingLastPathComponent().appendingPathComponent(name)
        if keepingOriginal {
            try? FileManager.default.copyItem(at: listURL, to: destination)
        } else {
            try? FileManager.default.moveItem(at: listURL, to: destination)
        }
        Self.log.error("historial.json no se pudo leer entero; apartado como \(name, privacy: .public)")
    }

    /// Quien borra el historial quiere que no quede nada legible: tampoco lo apartado.
    func removeSetAside() {
        let root = listURL.deletingLastPathComponent()
        let files = (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? []
        for file in files where file.hasPrefix("historial-") {
            try? FileManager.default.removeItem(at: root.appendingPathComponent(file))
        }
    }

    /// Sin lista, las imágenes de la carpeta siguen valiendo: vuelven al
    /// historial con su fecha. Si no, la limpieza las daría por sobrantes.
    private func recoverImages() -> [ClipItem] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: imagesURL, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files
            .filter { $0.pathExtension == "png" }
            .map { url in
                let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                return ClipItem(id: UUID(), kind: .image, text: nil, imageFile: url.lastPathComponent, date: date ?? .distantPast)
            }
            .sorted { $0.date > $1.date }
    }

    func saveItems(_ items: [ClipItem]) {
        do {
            try JSONEncoder().encode(items).write(to: listURL, options: .atomic)
        } catch {
            Self.log.error("No se pudo guardar el historial: \(error, privacy: .public)")
        }
    }

    /// El portapapeles suele traer TIFF, que pesa varias veces más que PNG.
    /// Una captura entera tarda ~0,2 s: se llama fuera del hilo principal.
    nonisolated static func encode(_ data: Data) -> EncodedImage? {
        guard let png = NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:]) else { return nil }
        return EncodedImage(name: SHA256.hash(data: png).map { String(format: "%02x", $0) }.joined() + ".png", png: png)
    }

    /// Devuelve false si no se pudo escribir.
    func save(_ image: EncodedImage) -> Bool {
        guard !FileManager.default.fileExists(atPath: imageURL(image.name).path) else { return true }
        do {
            try image.png.write(to: imageURL(image.name), options: .atomic)
            return true
        } catch {
            Self.log.error("No se pudo guardar una imagen: \(error, privacy: .public)")
            return false
        }
    }

    /// El tamaño de verdad: en memoria solo hay miniaturas.
    func pixelSize(of name: String) -> CGSize? {
        if let known = pixelSizes[name] { return known }
        guard let source = CGImageSourceCreateWithURL(imageURL(name) as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        let size = CGSize(width: width, height: height)
        pixelSizes[name] = size
        return size
    }

    func image(named name: String, size: ThumbnailSize) -> NSImage? {
        let cache = size == .small ? smallThumbnails : previews
        if let cached = cache.object(forKey: name as NSString) { return cached }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: size.rawValue,
        ] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(imageURL(name) as CFURL, nil),
              let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        // Tamaño en puntos de pantalla Retina (2 px por punto).
        let image = NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width / 2, height: cgImage.height / 2))
        cache.setObject(image, forKey: name as NSString)
        return image
    }

    /// El PNG tal cual, para el portapapeles.
    func pngData(named name: String) -> Data? {
        try? Data(contentsOf: imageURL(name))
    }

    private func imageURL(_ name: String) -> URL {
        imagesURL.appendingPathComponent(name)
    }

    /// Borra los PNG que ya no usa ningún elemento del historial.
    func removeUnusedImages(keeping items: [ClipItem]) {
        let used = Set(items.compactMap(\.imageFile))
        let files = (try? FileManager.default.contentsOfDirectory(atPath: imagesURL.path)) ?? []
        for file in files where !used.contains(file) {
            try? FileManager.default.removeItem(at: imagesURL.appendingPathComponent(file))
            smallThumbnails.removeObject(forKey: file as NSString)
            previews.removeObject(forKey: file as NSString)
            pixelSizes[file] = nil
        }
    }
}
