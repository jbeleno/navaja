import Foundation

/// Los GIF que añades tú: un clip de una peli, un meme… Viven en
/// `Application Support/Navaja/mis-gifs/`; lo que haya en esa carpeta sale en el menú.
enum GifLibrary {
    enum Failure: Error { case unreachable, notAnimation, tooBig }

    static let ownFolder = folder("mis-gifs")
    private static let maxBytes = 25_000_000

    static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Navaja", isDirectory: true)
    }

    static func folder(_ name: String, in root: URL = root) -> URL {
        let folder = root.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static var lines: [CharacterLine] {
        let files = (try? FileManager.default.contentsOfDirectory(at: ownFolder, includingPropertiesForKeys: nil)) ?? []
        return files.filter { $0.pathExtension.lowercased() == "gif" }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { CharacterLine(forms: [.own($0.lastPathComponent)], names: [$0.deletingPathExtension().lastPathComponent], group: .own) }
    }

    static func add(file: URL) throws -> CharacterLine {
        guard let data = try? Data(contentsOf: file) else { throw Failure.unreachable }
        return try save(data, name: file.deletingPathExtension().lastPathComponent)
    }

    /// Un enlace directo o la página de Giphy o Tenor donde se ve el GIF.
    static func add(link: String) async throws -> CharacterLine {
        guard let url = URL(string: link.trimmingCharacters(in: .whitespacesAndNewlines)), url.scheme == "https" else { throw Failure.unreachable }
        var (data, isPage) = try await fetch(url)
        if isPage {
            guard let gif = gifLink(inPage: String(decoding: data, as: UTF8.self)) else { throw Failure.notAnimation }
            (data, isPage) = try await fetch(gif)
        }
        return try save(data, name: name(from: url))
    }

    /// El primer GIF que anuncia una página (`og:image` y parecidos).
    static func gifLink(inPage html: String) -> URL? {
        let links = html.matches(of: #/https://[^"'\s<>\\]+?\.gif/#).map { String($0.output) }
        return links.first.flatMap { URL(string: $0) }
    }

    /// Deja de bajar en cuanto pasa del límite, lo anuncie el servidor o no.
    private static func fetch(_ url: URL) async throws -> (data: Data, isPage: Bool) {
        guard let (bytes, response) = try? await URLSession.shared.bytes(from: url),
              let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw Failure.unreachable }
        guard http.expectedContentLength <= Int64(maxBytes) else { throw Failure.tooBig }
        var data = Data()
        do {
            for try await byte in bytes {
                data.append(byte)
                guard data.count <= maxBytes else { throw Failure.tooBig }
            }
        } catch is URLError {
            throw Failure.unreachable
        }
        return (data, http.mimeType?.contains("html") == true)
    }

    private static func save(_ data: Data, name: String) throws -> CharacterLine {
        guard data.count <= maxBytes else { throw Failure.tooBig }
        guard data.starts(with: Data("GIF8".utf8)), SpriteDecoder.gif(data, mirrors: false) != nil else { throw Failure.notAnimation }
        var file = "\(name).gif"
        var copy = 2
        while FileManager.default.fileExists(atPath: ownFolder.appendingPathComponent(file).path) {
            file = "\(name) \(copy).gif"
            copy += 1
        }
        try data.write(to: ownFolder.appendingPathComponent(file), options: .atomic)
        return CharacterLine(forms: [.own(file)], names: [(file as NSString).deletingPathExtension], group: .own)
    }

    /// «…/gifs/funny-cat-dancing-AbC123xYz» → «funny cat dancing».
    private static func name(from url: URL) -> String {
        var words = url.deletingPathExtension().lastPathComponent.split(whereSeparator: { "-_ ".contains($0) }).map(String.init)
        words.removeAll { $0.lowercased() == "gif" }
        if words.count > 1, let last = words.last, last.contains(where: \.isNumber) { words.removeLast() }
        let clean = words.joined(separator: " ").filter { $0.isLetter || $0.isNumber || $0 == " " }
        return clean.isEmpty ? "GIF" : String(clean.prefix(40))
    }
}
