import Foundation

/// El catálogo público de Petdex (petdex.dev): miles de personajes animados
/// hechos por aficionados. Solo se descarga la lista (2 MB) al buscar uno, y
/// se guarda una semana.
enum PetdexGallery {
    private struct Manifest: Decodable {
        struct Pet: Decodable {
            let slug: String
            let displayName: String
            let spritesheetUrl: String
        }
        let pets: [Pet]
    }

    private static let assets = "https://assets.petdex.dev/"
    private static let manifestURL = URL(string: "https://petdex.dev/api/manifest")!
    private static let file = GifLibrary.folder("personajes").appendingPathComponent("petdex.json")
    private static let maxAge: TimeInterval = 7 * 86400

    static func sheetURL(path: String) -> URL? { URL(string: assets + path) }

    /// Por nombre, los más parecidos primero.
    static func search(_ query: String) async -> [CharacterLine] {
        let words = normalized(query).split(separator: " ")
        guard !words.isEmpty else { return [] }
        let wanted = words.joined(separator: " ")
        let found = await pets().compactMap { pet -> (rank: Int, line: CharacterLine)? in
            let name = normalized(pet.displayName), slug = normalized(pet.slug)
            guard words.allSatisfy({ name.contains($0) || slug.contains($0) }), pet.spritesheetUrl.hasPrefix(assets) else { return nil }
            let rank = name == wanted || slug == wanted ? 0 : name.hasPrefix(wanted) || slug.hasPrefix(wanted) ? 1 : 2
            let path = String(pet.spritesheetUrl.dropFirst(assets.count))
            return (rank, CharacterLine(forms: [.petdex(path)], names: [pet.displayName], group: .anime))
        }
        return found.enumerated().sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }.map(\.element.line)
    }

    private static func pets() async -> [Manifest.Pet] {
        let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        let saved = try? Data(contentsOf: file)
        if let saved, let modified, Date().timeIntervalSince(modified) < maxAge, let pets = parse(saved) { return pets }
        guard let (data, response) = try? await URLSession.shared.data(from: manifestURL),
              (response as? HTTPURLResponse)?.statusCode == 200, let pets = parse(data) else { return saved.flatMap(parse) ?? [] }
        try? data.write(to: file, options: .atomic)
        return pets
    }

    private static func parse(_ data: Data) -> [Manifest.Pet]? {
        try? JSONDecoder().decode(Manifest.self, from: data).pets
    }

    private static func normalized(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).replacingOccurrences(of: "-", with: " ")
    }
}
