import SwiftUI

/// Las notas al ver una ficha. Clic en un elemento de lista lo copia;
/// doble clic en una celda de tabla copia esa celda.
struct NoteBlocksView: View {
    let blocks: [NoteBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(blocks.filter { !$0.isEmpty }) { block in
                switch block.kind {
                case .text:
                    Text(block.text)
                        .font(.system(size: 13))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                case .list:
                    ListBlockView(block: block)
                case .table:
                    TableBlockView(block: block)
                }
            }
        }
    }
}

/// Copia sin dejar rastro en el historial y avisa.
@MainActor
private func copyValue(_ value: String) {
    SecretClipboard.copy(value, clearsLater: false)
    Toast.show("Copiado: \(value.prefix(40))", kind: .copied)
}

private struct BlockHeader: View {
    let title: String
    let hint: String
    let copyAll: String

    var body: some View {
        HStack(spacing: 6) {
            Text(title.isEmpty ? hint : title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(title.isEmpty ? .secondary : .primary)
            Spacer()
            Button { copyValue(copyAll) } label: { Image(systemName: "doc.on.doc") }
                .buttonStyle(.borderless)
                .help("Copiar todo")
                .accessibilityLabel(title.isEmpty ? "Copiar todo" : "Copiar todo: \(title)")
        }
    }
}

private struct ListBlockView: View {
    let block: NoteBlock
    @State private var hovered: Int?

    private var items: [String] { block.items.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            BlockHeader(title: block.title, hint: "Lista · clic para copiar", copyAll: items.joined(separator: "\n"))
            VStack(alignment: .leading, spacing: 1) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    HStack(spacing: 8) {
                        Circle().fill(.secondary).frame(width: 4, height: 4)
                        Text(item).font(.system(size: 13))
                        Spacer()
                        if hovered == index {
                            Image(systemName: "doc.on.doc").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 5).fill(hovered == index ? Color.primary.opacity(0.07) : .clear))
                    .contentShape(Rectangle())
                    .onHover { hovered = $0 ? index : (hovered == index ? nil : hovered) }
                    .pressable { copyValue(item) }
                }
            }
        }
    }
}

private struct TableBlockView: View {
    let block: NoteBlock
    @State private var hovered: [Int]?

    var body: some View {
        let table = block.normalized()
        VStack(alignment: .leading, spacing: 4) {
            BlockHeader(
                title: table.title,
                hint: "Tabla · doble clic en una celda para copiarla",
                copyAll: table.rows.map { $0.joined(separator: "\t") }.joined(separator: "\n")
            )
            Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(Array(table.rows.enumerated()), id: \.offset) { row, cells in
                    GridRow {
                        ForEach(Array(cells.enumerated()), id: \.offset) { column, cell in
                            cellView(cell, row: row, column: column)
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary))
        }
    }

    private func cellView(_ cell: String, row: Int, column: Int) -> some View {
        let isHovered = hovered == [row, column]
        return Text(cell.isEmpty ? " " : cell)
            .font(.system(size: 13, weight: row == 0 ? .semibold : .regular))
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(background(row: row, hovered: isHovered))
            .overlay(Rectangle().strokeBorder(.quaternary, lineWidth: 0.5))
            .contentShape(Rectangle())
            .onHover { hovered = $0 ? [row, column] : (isHovered ? nil : hovered) }
            .onTapGesture(count: 2) { if !cell.isEmpty { copyValue(cell) } }
            .accessibilityAction(named: "Copiar") { if !cell.isEmpty { copyValue(cell) } }
            .help(cell.isEmpty ? "" : "Doble clic para copiar")
    }

    private func background(row: Int, hovered: Bool) -> Color {
        if hovered { return Color.accentColor.opacity(0.18) }
        if row == 0 { return Color.primary.opacity(0.08) }
        return row.isMultiple(of: 2) ? Color.primary.opacity(0.03) : .clear
    }
}
