import Foundation
import os

/// Dónde vive la bóveda y su copia en iCloud Drive.
/// - Local: `~/Library/Application Support/Navaja/boveda.navaja`
/// - iCloud: `iCloud Drive/Navaja/boveda.navaja` (siempre la última) y
///   `iCloud Drive/Navaja/copias/boveda-AAAA-MM-DD.navaja` (una por día, las 15 últimas).
///   Lo que otro Mac dejó allí se aparta en `copias/otra-boveda-….navaja` y no se borra.
/// Las copias van cifradas igual que la local: sin la contraseña maestra no sirven de nada.
struct VaultStore: Sendable {
    static let standard = VaultStore(
        localFolder: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Navaja", isDirectory: true),
        iCloudFolder: FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs/Navaja", isDirectory: true)
    )

    private static let fileName = "boveda.navaja"
    private static let dailyCopiesKept = 15
    private static let log = Logger(subsystem: "com.jesusbeleno.navaja", category: "vault")

    let localFolder: URL
    let iCloudFolder: URL

    var localURL: URL { localFolder.appendingPathComponent(Self.fileName) }
    var iCloudURL: URL { iCloudFolder.appendingPathComponent(Self.fileName) }

    enum Presence {
        case none
        case readable
        /// Hay bóveda pero no se puede leer: dañada, o iCloud aún no la ha bajado.
        case unreadable
    }

    var presence: Presence {
        if loadEnvelope() != nil { return .readable }
        return [localURL, iCloudURL].contains(where: Self.exists) ? .unreadable : .none
    }

    /// iCloud Drive deja `.nombre.icloud` en lugar de un archivo sin descargar.
    private static func exists(_ url: URL) -> Bool {
        let placeholder = url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).icloud")
        return [url, placeholder].contains { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Pide a iCloud Drive que baje la copia, si está pendiente.
    func requestDownload() {
        try? FileManager.default.startDownloadingUbiquitousItem(at: iCloudURL)
    }

    /// La local si existe; si no (Mac nuevo), la copia de iCloud.
    func loadEnvelope() -> VaultCrypto.Envelope? {
        envelope(at: localURL) ?? envelope(at: iCloudURL)
    }

    private func envelope(at url: URL) -> VaultCrypto.Envelope? {
        guard let data = try? Data(contentsOf: url),
              let envelope = try? JSONDecoder().decode(VaultCrypto.Envelope.self, from: data), envelope.isSupported else { return nil }
        return envelope
    }

    var existsOnlyInICloud: Bool {
        !FileManager.default.fileExists(atPath: localURL.path) && FileManager.default.fileExists(atPath: iCloudURL.path)
    }

    enum Backup {
        case updated
        /// En iCloud había otra bóveda, o cambios de otro Mac: se han apartado en `copias/`.
        case updatedKeepingAnother
        /// La local sí se guardó.
        case failed
    }

    /// Lo que hay en el Mac ya no es lo que se abrió: guardar encima perdería ese cambio.
    struct ChangedOnDisk: Error {}

    var localData: Data? { try? Data(contentsOf: localURL) }

    /// Guarda en local, donde tiene que seguir `opened`, y si iCloud Drive está activo actualiza las copias.
    func save(_ data: Data, replacing opened: Data?) throws -> Backup {
        guard localData == opened else { throw ChangedOnDisk() }
        try FileManager.default.createDirectory(at: localFolder, withIntermediateDirectories: true)
        let hasAnother = hasAnotherInICloud
        try setAsideIfUnreadable()
        try data.write(to: localURL, options: .atomic)
        return backUp(data, keepingAnother: hasAnother)
    }

    /// Este Mac deja lo mismo en los dos sitios: si no coinciden, lo de iCloud es de otro.
    private var hasAnotherInICloud: Bool {
        guard envelope(at: localURL) != nil, FileManager.default.fileExists(atPath: iCloudURL.path) else { return false }
        let status = try? iCloudURL.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]).ubiquitousItemDownloadingStatus
        // Leer una sin bajar esperaría a la red.
        guard status == nil || status == .current else { return true }
        return !FileManager.default.contentsEqual(atPath: localURL.path, andPath: iCloudURL.path)
    }

    /// Se abrió la de iCloud porque la del Mac no se entiende: puede ser de una Navaja más nueva, y no se pisa.
    private func setAsideIfUnreadable() throws {
        guard FileManager.default.fileExists(atPath: localURL.path), envelope(at: localURL) == nil else { return }
        let name = "boveda-ilegible-\(Int(Date().timeIntervalSince1970)).navaja"
        try FileManager.default.moveItem(at: localURL, to: localFolder.appendingPathComponent(name))
        Self.log.error("La bóveda del Mac no se pudo leer; apartada como \(name, privacy: .public)")
    }

    /// Crear su carpeta con iCloud Drive apagado daría por hecha una copia que no sale del Mac.
    var isICloudDriveOn: Bool {
        FileManager.default.fileExists(atPath: iCloudFolder.deletingLastPathComponent().path)
    }

    private func backUp(_ data: Data, keepingAnother: Bool) -> Backup {
        let copies = iCloudFolder.appendingPathComponent("copias", isDirectory: true)
        guard isICloudDriveOn else { return .failed }
        do {
            try FileManager.default.createDirectory(at: copies, withIntermediateDirectories: true)
            if keepingAnother {
                let name = "otra-boveda-\(Int(Date().timeIntervalSince1970)).navaja"
                try FileManager.default.moveItem(at: iCloudURL, to: copies.appendingPathComponent(name))
            }
            try data.write(to: iCloudURL, options: .atomic)
            try data.write(to: copies.appendingPathComponent(Self.dailyCopyName(for: Date())), options: .atomic)
            Self.pruneDailyCopies(in: copies)
            return keepingAnother ? .updatedKeepingAnother : .updated
        } catch {
            Self.log.error("No se pudo copiar la bóveda a iCloud: \(error, privacy: .public)")
            return .failed
        }
    }

    /// Con el día de aquí: el formato ISO de Foundation usa UTC si no se le dice otra cosa.
    static func dailyCopyName(for date: Date, timeZone: TimeZone = .current) -> String {
        "boveda-\(date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day())).navaja"
    }

    private static func pruneDailyCopies(in folder: URL) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        let dated = files.filter { $0.hasPrefix("boveda-") && $0.hasSuffix(".navaja") }.sorted()
        for old in dated.dropLast(dailyCopiesKept) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(old))
        }
    }
}
