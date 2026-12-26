import AppKit

/// Pasa las fichas a la app Contraseñas (llavero de iCloud). Ninguna app de
/// terceros puede escribir ahí directamente: se genera el CSV que Contraseñas
/// sabe importar (Archivo → Importar contraseñas), en Descargas.
enum PasswordsExporter {
    struct Result {
        let file: URL
        let exported: Int
        /// Fichas sin contraseña (solo notas): Contraseñas no las acepta.
        let skipped: [String]
    }

    static func export(_ entries: [VaultEntry]) throws -> Result {
        let folder = try FileManager.default.url(for: .downloadsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let file = folder.appendingPathComponent("Navaja para Contraseñas.csv")
        let logins = entries.filter { !$0.password.isEmpty }
        let skipped = entries.filter { $0.password.isEmpty }.map { $0.title.isEmpty ? "Sin título" : $0.title }
        try Data(csv(logins).utf8).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        return Result(file: file, exported: logins.count, skipped: skipped)
    }

    static func csv(_ logins: [VaultEntry]) -> String {
        let rows = [["Title", "URL", "Username", "Password", "Notes", "OTPAuth"]] + logins.map { entry in
            [entry.title, entry.url?.absoluteString ?? "", entry.username, entry.password, notes(entry.blocks), ""]
        }
        return rows.map { $0.map(quote).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    /// Abre Contraseñas y deja el CSV seleccionado en el Finder para elegirlo al importar.
    static func openPasswordsApp(selecting file: URL) {
        NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: "/System/Applications/Passwords.app"), configuration: .init())
        NSWorkspace.shared.activateFileViewerSelecting([file])
    }

    private static func notes(_ blocks: [NoteBlock]) -> String {
        blocks.filter { !$0.isEmpty }.map { block in
            let title = block.title.isEmpty ? "" : block.title + "\n"
            switch block.kind {
            case .text:
                return block.text
            case .list:
                return title + block.items.filter { !$0.isEmpty }.map { "• " + $0 }.joined(separator: "\n")
            case .table:
                return title + block.normalized().rows.map { $0.joined(separator: " | ") }.joined(separator: "\n")
            }
        }.joined(separator: "\n\n")
    }

    private static func quote(_ field: String) -> String {
        "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
