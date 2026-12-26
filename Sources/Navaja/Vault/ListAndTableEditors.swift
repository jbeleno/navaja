import SwiftUI

/// Una casilla por elemento. ⏎ en un elemento crea el siguiente.
struct ListBlockEditor: View {
    @Binding var items: [String]
    @FocusState private var focused: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(items.indices, id: \.self) { index in
                HStack(spacing: 6) {
                    Circle().fill(.secondary).frame(width: 4, height: 4)
                    TextField("Elemento", text: binding(index))
                        .textFieldStyle(.roundedBorder)
                        .focused($focused, equals: index)
                        .onSubmit { addItem(after: index) }
                    Button { remove(index) } label: { Image(systemName: "minus.circle") }
                        .accessibilityLabel("Quitar este elemento")
                        .buttonStyle(.borderless)
                        .foregroundStyle(.secondary)
                }
            }
            Button { addItem(after: items.count - 1) } label: { Label("Añadir elemento", systemImage: "plus") }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
        }
    }

    /// Acceso seguro: si se borra un elemento mientras SwiftUI aún pinta, no revienta.
    private func binding(_ index: Int) -> Binding<String> {
        Binding(
            get: { items.indices.contains(index) ? items[index] : "" },
            set: { if items.indices.contains(index) { items[index] = $0 } }
        )
    }

    private func addItem(after index: Int) {
        let position = min(index + 1, items.count)
        items.insert("", at: position)
        focused = position
    }

    private func remove(_ index: Int) {
        guard items.indices.contains(index) else { return }
        items.remove(at: index)
        if items.isEmpty { items = [""] }
    }
}

/// Rejilla de casillas. La primera fila es la cabecera.
struct TableBlockEditor: View {
    @Binding var rows: [[String]]

    private var columns: Int { rows.map(\.count).max() ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Grid(horizontalSpacing: 4, verticalSpacing: 4) {
                ForEach(rows.indices, id: \.self) { row in
                    GridRow {
                        ForEach(0..<columns, id: \.self) { column in
                            TextField(row == 0 ? "Columna" : "", text: cell(row, column))
                                .textFieldStyle(.roundedBorder)
                                .fontWeight(row == 0 ? .semibold : .regular)
                        }
                        Button { removeRow(row) } label: { Image(systemName: "minus.circle") }
                            .accessibilityLabel("Quitar esta fila")
                            .buttonStyle(.borderless)
                            .foregroundStyle(.secondary)
                            .help("Quitar esta fila")
                            .disabled(rows.count <= 1)
                    }
                }
            }
            HStack(spacing: 12) {
                Button { addRow() } label: { Label("Fila", systemImage: "plus") }
                Button { addColumn() } label: { Label("Columna", systemImage: "plus") }
                Button { removeLastColumn() } label: { Label("Columna", systemImage: "minus") }
                    .disabled(columns <= 1)
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11))
        }
    }

    private func cell(_ row: Int, _ column: Int) -> Binding<String> {
        Binding(
            get: { rows.indices.contains(row) && rows[row].indices.contains(column) ? rows[row][column] : "" },
            set: { value in
                guard rows.indices.contains(row) else { return }
                while rows[row].count <= column { rows[row].append("") }
                rows[row][column] = value
            }
        )
    }

    private func addRow() {
        rows.append(Array(repeating: "", count: max(columns, 1)))
    }

    private func removeRow(_ row: Int) {
        guard rows.count > 1, rows.indices.contains(row) else { return }
        rows.remove(at: row)
    }

    private func addColumn() {
        rows = rows.map { $0 + Array(repeating: "", count: columns - $0.count + 1) }
    }

    private func removeLastColumn() {
        guard columns > 1 else { return }
        rows = rows.map { Array($0.prefix(columns - 1)) }
    }
}
