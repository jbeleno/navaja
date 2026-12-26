import Foundation

/// Copia legible SIN cifrar de la bóveda, solo cuando la pides.
/// Es una página HTML sin JavaScript: el iPhone la abre directamente desde
/// Archivos → iCloud Drive → Navaja, con índice, listas y tablas.
enum VaultExporter {
    private static func file(in folder: URL) -> URL {
        folder.appendingPathComponent("Bóveda (sin cifrar).html")
    }

    /// Fecha de la última copia legible, para recordar si está vieja.
    static func lastExport(in folder: URL) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: file(in: folder).path))?[.modificationDate] as? Date
    }

    static func export(_ entries: [VaultEntry], to folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try html(entries).write(to: file(in: folder), atomically: true, encoding: .utf8)
    }

    static func html(_ entries: [VaultEntry]) -> String {
        let date = Date().formatted(date: .long, time: .shortened)
        let index = entries.enumerated().map { "<a href=\"#f\($0.offset)\">\(escape($0.element.title))</a>" }.joined()
        let cards = entries.enumerated().map { card($0.element, anchor: "f\($0.offset)") }.joined(separator: "\n")
        return """
        <!doctype html>
        <html lang="es"><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Bóveda</title>
        <style>\(css)</style></head><body>
        <h1>Bóveda</h1>
        <p class="meta">Copia legible del \(date) · \(entries.count) fichas · sin cifrar: no la compartas</p>
        <nav>\(index)</nav>
        \(cards)
        </body></html>
        """
    }

    private static func card(_ entry: VaultEntry, anchor: String) -> String {
        var rows: [String] = []
        if let url = entry.url {
            rows.append(field("Enlace", "<a href=\"\(escape(url.absoluteString))\">\(escape(entry.link))</a>"))
        }
        if !entry.username.isEmpty { rows.append(field("Usuario", "<code>\(escape(entry.username))</code>")) }
        if !entry.password.isEmpty { rows.append(field("Contraseña", "<code>\(escape(entry.password))</code>")) }
        let blocks = entry.blocks.filter { !$0.isEmpty }.map(block).joined()
        return "<section id=\"\(anchor)\"><h2>\(escape(entry.title))</h2>\(rows.joined())\(blocks)</section>"
    }

    private static func field(_ label: String, _ value: String) -> String {
        "<div class=\"field\"><span>\(label)</span>\(value)</div>"
    }

    private static func block(_ block: NoteBlock) -> String {
        let title = block.title.isEmpty ? "" : "<h3>\(escape(block.title))</h3>"
        switch block.kind {
        case .text:
            return "<p>\(escape(block.text).replacingOccurrences(of: "\n", with: "<br>"))</p>"
        case .list:
            let items = block.items.filter { !$0.isEmpty }.map { "<li>\(escape($0))</li>" }.joined()
            return "\(title)<ul>\(items)</ul>"
        case .table:
            let rows = block.normalized().rows.enumerated().map { index, cells in
                let tag = index == 0 ? "th" : "td"
                return "<tr>" + cells.map { "<\(tag)>\(escape($0))</\(tag)>" }.joined() + "</tr>"
            }.joined()
            return "\(title)<div class=\"scroll\"><table>\(rows)</table></div>"
        }
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static let css = """
    :root{--bg:#f6f6f8;--card:#fff;--text:#1d1d1f;--muted:#6e6e73;--line:#e3e3e8;--accent:#2f5bd8}
    @media (prefers-color-scheme:dark){:root{--bg:#121214;--card:#1d1d20;--text:#f2f2f4;--muted:#9a9aa1;--line:#333338;--accent:#7c9cff}}
    body{margin:0;padding:16px;background:var(--bg);color:var(--text);font:16px/1.45 -apple-system,system-ui,sans-serif}
    h1{margin:4px 0}.meta{color:var(--muted);font-size:13px;margin:0 0 12px}
    nav{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:16px}
    nav a{background:var(--card);border:1px solid var(--line);border-radius:999px;padding:4px 10px;font-size:14px;color:var(--text);text-decoration:none}
    section{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:14px;margin-bottom:12px}
    h2{margin:0 0 8px;font-size:19px}h3{margin:12px 0 4px;font-size:14px;color:var(--muted)}
    .field{display:flex;flex-direction:column;margin:6px 0}.field span{font-size:12px;color:var(--muted)}
    code{font:15px ui-monospace,Menlo,monospace;user-select:all;-webkit-user-select:all;word-break:break-all}
    a{color:var(--accent)}ul{margin:4px 0;padding-left:20px}p{margin:8px 0}
    .scroll{overflow-x:auto}table{border-collapse:collapse;font-size:14px;min-width:100%}
    th,td{border:1px solid var(--line);padding:6px 8px;text-align:left;-webkit-user-select:all;user-select:all}
    th{background:var(--bg)}
    """
}
