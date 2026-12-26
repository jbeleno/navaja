import Foundation

/// Los sprites de los personajes. Se descargan la primera vez a
/// `Application Support/Navaja/` (`pokemon/` y `personajes/`) y no se suben a
/// ningún sitio.
@MainActor
final class SpriteStore {
    private var memory: [SpriteID: CharacterSprite] = [:]
    private var unreadable: [SpriteID: Int] = [:]
    private let pokemonFolder: URL
    private let charactersFolder: URL
    private let fetch: @Sendable (URL) async -> Data?

    init(root: URL = GifLibrary.root, fetch: @escaping @Sendable (URL) async -> Data? = SpriteStore.download) {
        pokemonFolder = GifLibrary.folder("pokemon", in: root)
        charactersFolder = GifLibrary.folder("personajes", in: root)
        self.fetch = fetch
    }

    func sprite(for id: SpriteID) async -> CharacterSprite? {
        if let cached = memory[id] { return cached }
        guard let data = await data(for: id) else { return nil }
        let sprite = await Task.detached(priority: .userInitiated) { Self.decode(data, id) }.value
        if let sprite { memory[id] = sprite } else { forgetDownload(id) }
        return sprite
    }

    /// Un GIF propio que ya no está, o algo que se descarga bien y nunca se entiende.
    func isHopeless(_ id: SpriteID) -> Bool {
        if case .own? = id.source { return true }
        return unreadable[id, default: 0] >= 5
    }

    /// Una descarga que no se entiende se borra, para pedirla otra vez.
    private func forgetDownload(_ id: SpriteID) {
        if case .own? = id.source { return }
        unreadable[id, default: 0] += 1
        if let file = file(for: id) { try? FileManager.default.removeItem(at: file) }
    }

    /// Lo deja en disco, sin ocupar memoria hasta que haga falta.
    func prefetch(_ id: SpriteID) async {
        guard !isOnDisk(id) else { return }
        _ = await data(for: id)
    }

    func isOnDisk(_ id: SpriteID) -> Bool {
        file(for: id).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }

    /// Solo se quedan en memoria las formas del personaje actual.
    func keep(only ids: [SpriteID]) {
        memory = memory.filter { ids.contains($0.key) }
    }

    nonisolated private static func decode(_ data: Data, _ id: SpriteID) -> CharacterSprite? {
        switch id.source {
        case .pokemon: SpriteDecoder.gif(data, mirrors: true)
        case .petdex: SpriteDecoder.sheet(data)
        case .remote, .own: SpriteDecoder.gif(data, mirrors: false)
        case nil: nil
        }
    }

    private func file(for id: SpriteID) -> URL? {
        switch id.source {
        case let .pokemon(dex): pokemonFolder.appendingPathComponent("\(dex).gif")
        case .petdex, .remote: charactersFolder.appendingPathComponent(id.cacheName)
        case let .own(name): GifLibrary.ownFolder.appendingPathComponent((name as NSString).lastPathComponent)
        case nil: nil
        }
    }

    private func data(for id: SpriteID) async -> Data? {
        guard let file = file(for: id) else { return nil }
        if let data = try? Data(contentsOf: file) { return data }
        guard let data = await download(id) else { return nil }
        try? data.write(to: file, options: .atomic)
        return data
    }

    private func download(_ id: SpriteID) async -> Data? {
        switch id.source {
        case let .pokemon(dex):
            let base = "https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon"
            for path in ["other/showdown/\(dex).gif", "\(dex).png"] {
                if let url = URL(string: "\(base)/\(path)"), let data = await fetch(url) { return data }
            }
            return nil
        case let .petdex(path):
            guard let url = PetdexGallery.sheetURL(path: path), let sheet = await fetch(url) else { return nil }
            let compact = await Task.detached(priority: .utility) { SpriteDecoder.compactSheet(sheet) }.value
            if compact == nil { forgetDownload(id) }
            return compact
        case let .remote(url): return await fetch(url)
        case .own, nil: return nil
        }
    }

    nonisolated static func download(_ url: URL) async -> Data? {
        guard url.scheme == "https", let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
}
