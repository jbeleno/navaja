import Foundation

/// Un trozo de las notas de una ficha: texto libre, una lista o una tabla.
/// Se crean y editan con botones, sin escribir ningún formato.
struct NoteBlock: Identifiable, Codable, Equatable {
    enum Kind: String, Codable {
        case text
        case list
        case table
    }

    var id = UUID()
    var kind: Kind
    /// Nombre opcional de la lista o tabla («Códigos de respaldo», «Cuentas»…).
    var title = ""
    var text = ""
    var items: [String] = []
    /// La primera fila es la cabecera.
    var rows: [[String]] = []

    static func newText(_ text: String = "") -> NoteBlock {
        NoteBlock(kind: .text, text: text)
    }

    static func newList() -> NoteBlock {
        NoteBlock(kind: .list, items: [""])
    }

    static func newTable() -> NoteBlock {
        NoteBlock(kind: .table, rows: [["", ""], ["", ""]])
    }

    /// Tabla a partir de lo copiado en Excel, Numbers o Google Sheets
    /// (columnas separadas por tabulador) o de un CSV sencillo.
    static func table(fromPasted text: String) -> NoteBlock? {
        let lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !lines.isEmpty else { return nil }
        let separator: Character = lines[0].contains("\t") ? "\t" : (lines[0].contains(";") ? ";" : ",")
        let rows = lines.map { $0.split(separator: separator, omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) } }
        return NoteBlock(kind: .table, rows: rows).normalized()
    }

    var columnCount: Int { rows.map(\.count).max() ?? 0 }

    /// Todas las filas con el mismo número de columnas.
    func normalized() -> NoteBlock {
        var copy = self
        let columns = max(columnCount, 1)
        copy.rows = rows.map { $0 + Array(repeating: "", count: columns - $0.count) }
        return copy
    }

    var isEmpty: Bool {
        switch kind {
        case .text: text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .list: items.allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty }
        case .table: rows.joined().allSatisfy { $0.trimmingCharacters(in: .whitespaces).isEmpty }
        }
    }

    /// Para el buscador y para «copiar todo».
    var plainText: String {
        switch kind {
        case .text: text
        case .list: ([title] + items.map { "• \($0)" }).filter { !$0.isEmpty }.joined(separator: "\n")
        case .table: ([title] + rows.map { $0.joined(separator: "\t") }).filter { !$0.isEmpty }.joined(separator: "\n")
        }
    }
}
