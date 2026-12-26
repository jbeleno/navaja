import Foundation

/// De dónde sale un sprite. Se guarda como texto: «25» es el Pokémon 25,
/// «petdex:pets/goku-ea7c…/sprite.webp» un personaje de la galería Petdex,
/// «url:https://…» un GIF de internet y «mio:gato.gif» uno añadido a mano.
struct SpriteID: RawRepresentable, Hashable, Codable {
    enum Source {
        case pokemon(Int)
        case petdex(path: String)
        case remote(URL)
        case own(file: String)
    }

    let rawValue: String

    static func pokemon(_ dex: Int) -> SpriteID { SpriteID(rawValue: "\(dex)") }
    static func petdex(_ path: String) -> SpriteID { SpriteID(rawValue: "petdex:\(path)") }
    static func remote(_ url: String) -> SpriteID { SpriteID(rawValue: "url:\(url)") }
    static func own(_ file: String) -> SpriteID { SpriteID(rawValue: "mio:\(file)") }

    var source: Source? {
        if let dex = Int(rawValue) { return .pokemon(dex) }
        guard let colon = rawValue.firstIndex(of: ":") else { return nil }
        let value = String(rawValue[rawValue.index(after: colon)...])
        switch rawValue[..<colon] {
        case "petdex": return .petdex(path: value)
        case "url": return URL(string: value).map(Source.remote)
        case "mio": return .own(file: value)
        default: return nil
        }
    }

    /// Nombre de fichero para la copia en disco, sin nada que salga de su carpeta.
    var cacheName: String {
        String(rawValue.map { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") ? $0 : "_" }.suffix(120))
    }
}

/// De qué va cada personaje: así se agrupan en el menú y así se elige de
/// dónde sale el de cada hora.
enum CharacterGroup: String, Codable, CaseIterable {
    case pokemon = "Pokémon"
    case dragonBall = "Dragon Ball"
    case naruto = "Naruto"
    case onePiece = "One Piece"
    case jujutsu = "Jujutsu Kaisen"
    case kimetsu = "Kimetsu no Yaiba"
    case anime = "Más anime"
    case memes = "Memes"
    case movies = "Pelis y series"
    case games = "Videojuegos"
    case own = "Mis GIF"
}

/// Un personaje y sus formas, de la primera a la última: Charmander →
/// Charizard, o Goku → Super Saiyan → Blue.
struct CharacterLine: Codable, Equatable {
    let forms: [SpriteID]
    let names: [String]
    let group: CharacterGroup

    var id: String { forms[0].rawValue }

    init(forms: [SpriteID], names: [String], group: CharacterGroup) {
        self.forms = forms
        self.names = names
        self.group = group
    }

    private enum CodingKeys: String, CodingKey { case forms, names, group, dex }

    /// También lee lo guardado cuando solo había Pokémon (`dex`).
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        names = try values.decode([String].self, forKey: .names)
        group = try values.decodeIfPresent(CharacterGroup.self, forKey: .group) ?? .pokemon
        forms = try values.decodeIfPresent([SpriteID].self, forKey: .forms)
            ?? values.decode([Int].self, forKey: .dex).map(SpriteID.pokemon)
        guard !forms.isEmpty, forms.count == names.count else {
            throw DecodingError.dataCorruptedError(forKey: .names, in: values, debugDescription: "Formas y nombres no cuadran")
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(forms, forKey: .forms)
        try values.encode(names, forKey: .names)
        try values.encode(group, forKey: .group)
    }

    /// Nivel desde el que se tiene cada forma (la primera, desde el 1).
    var evolutionLevels: [Int] {
        switch forms.count {
        case 1: [1]
        case 2: [1, 12]
        default: Array([1, 8, 20, 32].prefix(forms.count))
        }
    }

    func stage(atLevel level: Int) -> Int {
        evolutionLevels.lastIndex { level >= $0 } ?? 0
    }

    /// Alto en puntos de cada forma (el notch mide 32). Los Pokémon crecen al evolucionar.
    func height(stage: Int) -> CGFloat {
        guard group == .pokemon else { return 30 }
        switch forms.count {
        case 1: return 29
        case 2: return [25, 30][min(stage, 1)]
        default: return [25, 28, 30, 30][min(stage, 3)]
        }
    }

    /// Lo que dice el aviso al cambiar de forma.
    func evolutionText(from: Int, to: Int) -> String {
        group == .pokemon ? "¡\(names[from]) evolucionó a \(names[to])!" : "¡\(names[from]) se transformó en \(names[to])!"
    }
}
