import SwiftUI

/// Hay una bóveda guardada pero no se puede leer. No se ofrece crear otra:
/// la nueva pisaría la copia de iCloud.
struct VaultUnreadableView: View {
    @ObservedObject var session: VaultSession

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.icloud")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.secondary)
            Text("No se puede leer tu bóveda")
                .font(.title3.weight(.semibold))
            Text("Existe, pero iCloud Drive aún no la ha descargado o el archivo está dañado. Espera a que termine y reintenta. Si sigue igual, en «copias» hay una por día.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            HStack(spacing: 10) {
                Button("Abrir la carpeta") { NSWorkspace.shared.open(session.store.iCloudFolder) }
                Button("Reintentar") { session.refreshPresence() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
