import Foundation

/// Una ficha de la bóveda. Todo va cifrado en disco, no solo la contraseña.
struct VaultEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var link: String
    var username: String
    var password: String
    var blocks: [NoteBlock]
    var updatedAt = Date()

    init(title: String, link: String, username: String, password: String, blocks: [NoteBlock] = []) {
        self.title = title
        self.link = link
        self.username = username
        self.password = password
        self.blocks = blocks
    }

    static func empty() -> VaultEntry {
        VaultEntry(title: "", link: "", username: "", password: "")
    }

    /// El dominio del enlace, para mostrarlo debajo del título.
    var host: String? {
        let raw = link.contains("://") ? link : "https://\(link)"
        return URL(string: raw)?.host()
    }

    var url: URL? {
        guard !link.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return URL(string: link.contains("://") ? link : "https://\(link)")
    }

    /// La búsqueda mira todo menos la contraseña, sin mayúsculas ni tildes.
    func matches(_ tokens: [String]) -> Bool {
        guard !tokens.isEmpty else { return true }
        let haystack = ([title, link, username] + blocks.map(\.plainText)).joined(separator: " ")
        return tokens.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    // MARK: - Disco
    // Las primeras versiones guardaban las notas como un texto suelto (`notes`):
    // al leerlas se convierten en un bloque de texto.

    private enum CodingKeys: String, CodingKey {
        case id, title, link, username, password, blocks, notes, updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        link = try container.decode(String.self, forKey: .link)
        username = try container.decode(String.self, forKey: .username)
        password = try container.decode(String.self, forKey: .password)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        blocks = try container.decodeIfPresent([NoteBlock].self, forKey: .blocks) ?? []
        if blocks.isEmpty, let notes = try container.decodeIfPresent(String.self, forKey: .notes), !notes.isEmpty {
            blocks = [.newText(notes)]
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(link, forKey: .link)
        try container.encode(username, forKey: .username)
        try container.encode(password, forKey: .password)
        try container.encode(blocks, forKey: .blocks)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}
