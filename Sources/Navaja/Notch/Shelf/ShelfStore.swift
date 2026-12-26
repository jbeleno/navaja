import AppKit

/// Estante del notch: archivos que sueltas ahí para llevarlos luego a otro
/// sitio. Guarda la ruta, no una copia: si mueves o borras el original,
/// desaparece del estante. Sobrevive a reinicios.
@MainActor
final class ShelfStore: ObservableObject {
    /// Los que se pueden usar ahora mismo.
    @Published private(set) var files: [URL] = []
    /// Todos, también los de un disco que ahora no está conectado: vuelven con él.
    private var saved: [URL]
    private let storeURL: URL

    init(storeURL: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.storeURL = storeURL ?? support.appendingPathComponent("Navaja/estante.json")
        let paths = (try? Data(contentsOf: self.storeURL)).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        saved = paths.map { URL(fileURLWithPath: $0) }
        pruneMissing()
    }

    func add(_ urls: [URL]) {
        for url in urls where !saved.contains(where: { $0.path == url.path }) {
            saved.append(url)
        }
        save()
    }

    func remove(_ url: URL) {
        saved.removeAll { $0 == url }
        save()
    }

    /// Solo lo que se ve.
    func clear() {
        saved.removeAll(where: files.contains)
        save()
    }

    /// Quita lo que ya no existe en disco.
    func pruneMissing() {
        let existing = saved.filter { Self.exists($0) || !Self.isDiskConnected($0) }
        guard existing != saved else { return refreshFiles() }
        saved = existing
        save()
    }

    private func save() {
        refreshFiles()
        try? FileManager.default.createDirectory(at: storeURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(saved.map(\.path)).write(to: storeURL, options: .atomic)
    }

    private func refreshFiles() {
        let available = saved.filter(Self.exists)
        if available != files { files = available }
    }

    private static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    /// Los discos externos se montan en `/Volumes/<nombre>`.
    private static func isDiskConnected(_ url: URL) -> Bool {
        let parts = url.pathComponents
        guard parts.count > 2, parts[1] == "Volumes" else { return true }
        return FileManager.default.fileExists(atPath: "/Volumes/\(parts[2])")
    }
}
