import Foundation

/// Un aviso que llega de fuera por URL: `navaja://aviso?texto=…&tipo=caida|rojo|vuelve`.
/// Lo manda cualquier script que vigile algo. Cuándo avisar lo decide el script;
/// Navaja solo lo enseña.
struct MonitorNotice {
    let text: String
    let kind: Toast.Kind

    init?(url: URL) {
        guard url.scheme == "navaja", url.host == "aviso",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let text = items.first(where: { $0.name == "texto" })?.value, !text.isEmpty else { return nil }
        self.text = text
        switch items.first(where: { $0.name == "tipo" })?.value {
        case "vuelve": kind = .recovered
        case "rojo": kind = .alert
        default: kind = .down
        }
    }
}
