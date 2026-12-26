import Foundation

/// Cualquier Pokémon con su línea evolutiva, de la API pública PokeAPI.
enum PokeAPI {
    /// Cualquier Pokémon por nombre («gengar», «mr mime») o número, con su
    /// línea evolutiva y en qué forma de ella está. Pregunta a PokeAPI.
    static func resolve(_ query: String) async -> (line: CharacterLine, stage: Int)? {
        let slug = Self.slug(query)
        guard !slug.isEmpty,
              let species = await json("https://pokeapi.co/api/v2/pokemon-species/\(slug)"),
              let target = species["id"] as? Int,
              let chainURL = (species["evolution_chain"] as? [String: Any])?["url"] as? String,
              let chain = (await json(chainURL))?["chain"] as? [String: Any],
              let path = Self.path(in: chain, to: target) else { return nil }
        let line = CharacterLine(forms: path.map { .pokemon($0.dex) }, names: path.map(\.name), group: .pokemon)
        return (line, path.firstIndex { $0.dex == target } ?? 0)
    }

    /// Como los nombra PokeAPI: «Mr. Mime» es «mr-mime», «Flabébé» es «flabebe» y «Farfetch’d», «farfetchd».
    static func slug(_ name: String) -> String {
        let plain = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
            .replacingOccurrences(of: " ", with: "-")
        return plain.filter { !".:'’".contains($0) }
    }

    /// Camino desde la primera forma hasta `target`; si sigue evolucionando,
    /// por la primera rama (Eevee, Ralts… tienen varias).
    private static func path(in node: [String: Any], to target: Int) -> [(dex: Int, name: String)]? {
        guard let species = node["species"] as? [String: Any],
              let url = species["url"] as? String,
              let dex = Int(url.split(separator: "/").last ?? ""),
              let slug = species["name"] as? String else { return nil }
        let here = (dex, slug.split(separator: "-").map { $0.capitalized }.joined(separator: " "))
        let next = node["evolves_to"] as? [[String: Any]] ?? []
        if dex == target {
            var rest = [here]
            var branch = next.first
            while let current = branch, let step = Self.path(in: current, to: -1)?.first {
                rest.append(step)
                branch = (current["evolves_to"] as? [[String: Any]])?.first
            }
            return rest
        }
        if target == -1 { return [here] }
        for child in next {
            if let tail = Self.path(in: child, to: target) { return [here] + tail }
        }
        return nil
    }

    private static func json(_ url: String) async -> [String: Any]? {
        guard let url = URL(string: url), let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }
}
