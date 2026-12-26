import SwiftUI

/// Editor de las notas: una tarjeta por bloque y botones para añadir
/// texto, lista o tabla. Nada de formatos que escribir a mano.
struct NoteBlocksEditor: View {
    @Binding var blocks: [NoteBlock]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach($blocks) { $block in
                BlockCard(block: $block, onMoveUp: { move(block.id, by: -1) }, onDelete: { delete(block.id) })
            }
            HStack(spacing: 8) {
                Button { blocks.append(.newText()) } label: { Label("Texto", systemImage: "text.alignleft") }
                Button { blocks.append(.newList()) } label: { Label("Lista", systemImage: "list.bullet") }
                Button { blocks.append(.newTable()) } label: { Label("Tabla", systemImage: "tablecells") }
                Button { pasteTable() } label: { Label("Pegar tabla", systemImage: "doc.on.clipboard") }
                    .help("Crea una tabla con lo copiado en Excel, Numbers o Google Sheets")
            }
            .controlSize(.small)
        }
    }

    private func move(_ id: NoteBlock.ID, by offset: Int) {
        guard let index = blocks.firstIndex(where: { $0.id == id }), blocks.indices.contains(index + offset) else { return }
        blocks.swapAt(index, index + offset)
    }

    private func delete(_ id: NoteBlock.ID) {
        blocks.removeAll { $0.id == id }
    }

    private func pasteTable() {
        guard let text = NSPasteboard.general.string(forType: .string), let table = NoteBlock.table(fromPasted: text) else {
            Toast.show("No hay una tabla copiada", kind: .warning)
            return
        }
        blocks.append(table)
    }
}

private struct BlockCard: View {
    @Binding var block: NoteBlock
    let onMoveUp: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundStyle(.secondary)
                if block.kind == .text {
                    Text("Texto").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                } else {
                    TextField(block.kind == .list ? "Nombre de la lista (opcional)" : "Nombre de la tabla (opcional)", text: $block.title)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                }
                Spacer()
                Button(action: onMoveUp) { Image(systemName: "arrow.up") }.help("Subir").accessibilityLabel("Subir este bloque")
                Button(action: onDelete) { Image(systemName: "trash") }.help("Quitar este bloque").accessibilityLabel("Quitar este bloque")
            }
            .buttonStyle(.borderless)

            switch block.kind {
            case .text:
                TextEditor(text: $block.text)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 70)
            case .list:
                ListBlockEditor(items: $block.items)
            case .table:
                TableBlockEditor(rows: $block.rows)
            }
        }
        .padding(10)
        .background(Color(nsColor: .textBackgroundColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.quaternary))
    }

    private var icon: String {
        switch block.kind {
        case .text: "text.alignleft"
        case .list: "list.bullet"
        case .table: "tablecells"
        }
    }
}
