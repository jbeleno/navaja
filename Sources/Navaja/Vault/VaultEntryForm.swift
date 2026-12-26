import SwiftUI

/// Crear o editar una ficha. Cada campo con su etiqueta encima y el texto
/// alineado a la izquierda. ⌘S guarda, Cancelar descarta.
struct VaultEntryForm: View {
    @Binding var entry: VaultEntry
    let isNew: Bool
    let onSave: (VaultEntry) -> Void
    let onCancel: () -> Void

    @State private var revealed = false
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    labeled("Título") {
                        TextField("Banco, Netflix, Wi-Fi casa…", text: $entry.title)
                            .focused($titleFocused)
                    }
                    labeled("Enlace") { TextField("https://…", text: $entry.link) }
                    labeled("Usuario") { TextField("correo o usuario", text: $entry.username) }
                    labeled("Contraseña") { passwordField }
                    labeled("Notas") { NoteBlocksEditor(blocks: $entry.blocks) }
                }
                .textFieldStyle(.roundedBorder)
                .padding(16)
            }
            Divider().opacity(0.6)
            HStack {
                Spacer()
                Button("Cancelar", action: onCancel)
                Button(isNew ? "Añadir" : "Guardar") { onSave(entry) }
                    .keyboardShortcut("s", modifiers: .command)
                    .disabled(entry.title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .onAppear { titleFocused = isNew }
    }

    private var passwordField: some View {
        HStack(spacing: 6) {
            Group {
                if revealed {
                    TextField("", text: $entry.password)
                } else {
                    SecureField("", text: $entry.password)
                }
            }
            .font(.system(size: 13, design: .monospaced))
            Button { revealed.toggle() } label: { Image(systemName: revealed ? "eye.slash" : "eye") }
                .buttonStyle(.borderless)
                .help(revealed ? "Ocultar" : "Mostrar")
                .accessibilityLabel(revealed ? "Ocultar la contraseña" : "Mostrar la contraseña")
            Button("Generar") {
                entry.password = PasswordGenerator.make()
                revealed = true
            }
            .help("Contraseña aleatoria de 20 caracteres")
        }
    }

    private func labeled<Field: View>(_ label: String, @ViewBuilder field: () -> Field) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            field()
        }
    }
}
