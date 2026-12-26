import SwiftUI

/// Cómo se enseña lo encontrado: una línea para la lista y las coincidencias resaltadas.
enum ClipSearch {
    static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
    /// Por encima de esto no se resalta ni se resume: el texto se corta antes.
    static let maxCharacters = 5000

    static func tokens(_ query: String) -> [String] {
        query.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    /// Una línea para la lista: espacios y saltos colapsados y, si la
    /// coincidencia está lejos del principio, empieza un poco antes de ella.
    static func snippet(_ text: String, tokens: [String]) -> String {
        let flat = String(text.prefix(maxCharacters))
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        guard let first = tokens.compactMap({ flat.range(of: $0, options: options) })
            .min(by: { $0.lowerBound < $1.lowerBound }) else { return String(flat.prefix(300)) }
        let offset = flat.distance(from: flat.startIndex, to: first.lowerBound)
        guard offset > 40 else { return String(flat.prefix(300)) }
        let start = flat.index(first.lowerBound, offsetBy: -25)
        return "…" + String(flat[start...].prefix(300))
    }

    /// El texto con las coincidencias en negrita y color de acento.
    static func highlighted(_ text: String, tokens: [String], tint: Color = .accentColor) -> AttributedString {
        var attributed = AttributedString(text)
        for token in tokens {
            var searchStart = text.startIndex
            while let found = text.range(of: token, options: options, range: searchStart..<text.endIndex) {
                if let range = Range<AttributedString.Index>(found, in: attributed) {
                    attributed[range].inlinePresentationIntent = .stronglyEmphasized
                    attributed[range].foregroundColor = tint
                }
                searchStart = found.upperBound
            }
        }
        return attributed
    }
}
