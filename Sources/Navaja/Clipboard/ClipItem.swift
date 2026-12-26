import Foundation

struct ClipItem: Identifiable, Codable, Equatable, Sendable {
    enum Kind: String, Codable {
        case text
        case image
    }

    let id: UUID
    let kind: Kind
    let text: String?
    /// Nombre del PNG en la carpeta de imágenes. Es el hash del contenido,
    /// así dos copias de la misma imagen son el mismo archivo.
    let imageFile: String?
    let date: Date
    /// Los fijados no se van con los límites ni con «Borrar historial».
    var pinnedAt: Date?
    /// Lo que pone en la imagen; vacío si se miró y no hay texto.
    var recognizedText: String?

    var isPinned: Bool { pinnedAt != nil }

    /// Un texto que es solo un enlace.
    var isLink: Bool {
        guard let text, text.utf8.count < 4000 else { return false }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: \.isWhitespace), let url = URL(string: trimmed) else { return false }
        return ["http", "https"].contains(url.scheme?.lowercased()) && url.host() != nil
    }

    static func text(_ value: String) -> ClipItem {
        ClipItem(id: UUID(), kind: .text, text: value, imageFile: nil, date: Date())
    }

    static func image(file: String, date: Date = Date()) -> ClipItem {
        ClipItem(id: UUID(), kind: .image, text: nil, imageFile: file, date: date)
    }

    func hasSameContent(as other: ClipItem) -> Bool {
        kind == other.kind && text == other.text && imageFile == other.imageFile
    }
}
