import Foundation

/// Qué parte del historial se mira.
enum ClipFilter: String, CaseIterable, Sendable {
    case all = "Todo"
    case pinned = "Fijados"
    case text = "Texto"
    case links = "Enlaces"
    case images = "Imágenes"

    func includes(_ item: ClipItem) -> Bool {
        switch self {
        case .all: true
        case .pinned: item.isPinned
        case .text: item.kind == .text && !item.isLink
        case .links: item.isLink
        case .images: item.kind == .image
        }
    }
}

/// Busca en el historial: todas las palabras tienen que aparecer, en
/// cualquier orden, sin importar mayúsculas ni tildes («cancion» encuentra
/// «Canción»). Las imágenes se encuentran por el texto que llevan dentro o
/// escribiendo «imagen».
///
/// Quitar tildes es lo caro, así que se hace una vez por elemento y se
/// recuerda: cada letra que se escribe solo compara bytes.
struct ClipIndex {
    private struct Entry {
        let hasRecognizedText: Bool
        let bytes: [UInt8]
    }

    private var entries: [ClipItem.ID: Entry] = [:]

    mutating func search(_ items: [ClipItem], tokens: [String], filter: ClipFilter = .all) -> [ClipItem] {
        let needles = tokens.map(Self.fold)
        let found = items.filter { item in
            guard filter.includes(item) else { return false }
            guard !needles.isEmpty else { return true }
            let haystack = bytes(of: item)
            return needles.allSatisfy { Self.contains(haystack, $0) }
        }
        // En su orden, siempre el mismo: así ⌘1 es cada día el mismo fijado.
        return filter == .pinned ? found.sorted { ($0.pinnedAt ?? .distantPast) < ($1.pinnedAt ?? .distantPast) } : found
    }

    private mutating func bytes(of item: ClipItem) -> [UInt8] {
        let hasRecognizedText = item.recognizedText != nil
        if let entry = entries[item.id], entry.hasRecognizedText == hasRecognizedText { return entry.bytes }
        let text = item.kind == .image ? "imagen \(item.recognizedText ?? "")" : (item.text ?? "")
        let entry = Entry(hasRecognizedText: hasRecognizedText, bytes: Self.fold(text))
        entries[item.id] = entry
        return entry.bytes
    }

    private static func fold(_ text: String) -> [UInt8] {
        Array(text.folding(options: ClipSearch.options, locale: nil).utf8)
    }

    private static func contains(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
        haystack.withUnsafeBytes { hay in
            needle.withUnsafeBytes { memmem(hay.baseAddress, hay.count, $0.baseAddress, $0.count) != nil }
        }
    }
}
