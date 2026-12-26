import Foundation

/// `navaja://mascota?reaccion=love`, `?xp=50`, `?paseo`, `?pelea`: para ver cada
/// cosa de la mascota sin esperar a que pase.
enum MascotCommand: Equatable {
    case react(MascotReaction)
    case experience(Int)
    case parade
    case fight

    static func all(in url: URL) -> [MascotCommand] {
        guard url.scheme == "navaja", url.host == "mascota" else { return [] }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return items.compactMap { item in
            switch item.name {
            case "reaccion": item.value.flatMap(MascotReaction.init(rawValue:)).map(Self.react)
            case "xp": item.value.flatMap(Int.init).map(Self.experience)
            case "paseo": .parade
            case "pelea": .fight
            default: nil
            }
        }
    }
}
