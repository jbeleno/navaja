import SwiftUI

/// El pie de la bóveda: cuántas fichas hay, el último error y sus acciones.
struct VaultFooter: View {
    @ObservedObject var session: VaultSession
    let onNew: () -> Void

    @State private var lastExport: Date?

    /// Recuerda cuándo se hizo la copia legible, para saber si está vieja.
    private var readableCopyStatus: String {
        guard let lastExport else { return "· sin copia legible" }
        return "· legible: \(lastExport.formatted(.relative(presentation: .named)))"
    }

    private static func count(_ entries: Int) -> String { entries == 1 ? "1 ficha" : "\(entries) fichas" }

    var body: some View {
        HStack(spacing: 12) {
            if let error = session.exportError ?? session.lastError {
                Text(error).foregroundStyle(.red)
            } else {
                Text("\(Self.count(session.entries.count)) · copia cifrada automática en iCloud")
                Text(readableCopyStatus)
            }
            Spacer()
            Button {
                guard session.exportReadableCopy() else { return }
                lastExport = session.lastReadableCopy
                Toast.show("Copia legible actualizada en iCloud Drive", kind: .saved)
            } label: {
                Label("Copia legible", systemImage: "doc.richtext")
            }
            .help("Guarda una copia SIN cifrar para verla en el iPhone (Archivos → iCloud Drive → Navaja)")
            Button {
                guard let result = session.exportToPasswords() else { return }
                PasswordsExporter.openPasswordsApp(selecting: result.file)
                let skipped = result.skipped.isEmpty ? "" : " · \(result.skipped.count) sin contraseña se quedan aquí"
                Toast.show("En Descargas. En Contraseñas: Archivo → Importar contraseñas (\(Self.count(result.exported))\(skipped))", kind: .saved)
            } label: {
                Label("Pasar a Contraseñas", systemImage: "key.icloud")
            }
            .help("Deja en Descargas un archivo SIN cifrar para importar las fichas en la app Contraseñas (llavero de iCloud)")
            Button(action: onNew) {
                Label("Nueva", systemImage: "plus")
            }
            .keyboardShortcut("n", modifiers: .command)
            Button {
                session.lock()
            } label: {
                Label("Bloquear", systemImage: "lock")
            }
            .keyboardShortcut("l", modifiers: .command)
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .onAppear { lastExport = session.lastReadableCopy }
    }
}
