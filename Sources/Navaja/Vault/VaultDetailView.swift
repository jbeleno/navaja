import SwiftUI

/// La ficha abierta: cada dato con su botón de copiar.
struct VaultDetailView: View {
    let entry: VaultEntry
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var revealed = false
    @State private var copied: String?
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(entry.title.isEmpty ? "Sin título" : entry.title)
                        .font(.title2.weight(.semibold))
                        .textSelection(.enabled)
                    if let url = entry.url {
                        field("Enlace", value: entry.link, copyKey: "link") {
                            Button { NSWorkspace.shared.open(url) } label: { Image(systemName: "arrow.up.right.square") }
                                .help("Abrir en el navegador")
                                .accessibilityLabel("Abrir en el navegador")
                        }
                    }
                    if !entry.username.isEmpty {
                        field("Usuario", value: entry.username, copyKey: "user") { EmptyView() }
                    }
                    if !entry.password.isEmpty {
                        field("Contraseña", value: revealed ? entry.password : String(repeating: "•", count: 12), copyKey: "password", secret: entry.password) {
                            Button { revealed.toggle() } label: { Image(systemName: revealed ? "eye.slash" : "eye") }
                                .help(revealed ? "Ocultar" : "Mostrar")
                                .accessibilityLabel(revealed ? "Ocultar la contraseña" : "Mostrar la contraseña")
                        }
                    }
                    if entry.blocks.contains(where: { !$0.isEmpty }) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Notas").font(.caption).foregroundStyle(.secondary)
                            NoteBlocksView(blocks: entry.blocks)
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider().opacity(0.6)
            HStack {
                Text("Editada \(entry.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Borrar", role: .destructive) { confirmDelete = true }
                Button("Editar", action: onEdit).keyboardShortcut("e", modifiers: .command)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .confirmationDialog("¿Borrar «\(entry.title)»?", isPresented: $confirmDelete) {
            Button("Borrar", role: .destructive, action: onDelete)
        } message: {
            Text("Desaparece de la bóveda. Las copias diarias de iCloud de días anteriores aún la tendrán.")
        }
    }

    private func field<Extra: View>(
        _ label: String, value: String, copyKey: String, secret: String? = nil,
        @ViewBuilder extra: () -> Extra
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Text(value)
                    .accessibilityLabel(secret == nil || revealed ? value : "Oculta")
                    .font(.system(size: 13, design: secret == nil ? .default : .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                extra()
                Button {
                    SecretClipboard.copy(secret ?? value, clearsLater: secret != nil)
                    copied = copyKey
                } label: {
                    Image(systemName: copied == copyKey ? "checkmark" : "doc.on.doc")
                }
                .help(secret == nil ? "Copiar" : "Copiar (se borra del portapapeles a los 45 s)")
                .accessibilityLabel(copied == copyKey ? "\(label), copiado" : "Copiar \(label.lowercased())")
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 7))
        }
    }
}
