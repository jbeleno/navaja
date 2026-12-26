import Foundation

/// Sacar las fichas de la bóveda, solo cuando se pide.
extension VaultSession {
    /// Copia legible sin cifrar en iCloud Drive (solo cuando la pides).
    func exportReadableCopy() -> Bool {
        exportError = nil
        guard store.isICloudDriveOn else {
            exportError = "iCloud Drive está apagado: no hay dónde dejar la copia legible"
            return false
        }
        do {
            try VaultExporter.export(entries, to: store.iCloudFolder)
            return true
        } catch {
            exportError = "No se pudo escribir la copia legible"
            return false
        }
    }

    var lastReadableCopy: Date? { VaultExporter.lastExport(in: store.iCloudFolder) }

    /// CSV para importar en la app Contraseñas, en Descargas.
    func exportToPasswords() -> PasswordsExporter.Result? {
        exportError = nil
        do {
            return try PasswordsExporter.export(entries)
        } catch {
            exportError = "No se pudo preparar el archivo para Contraseñas"
            return nil
        }
    }
}
