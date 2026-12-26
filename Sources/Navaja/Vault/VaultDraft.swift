import Foundation

/// Una ficha que se está creando o editando. Vive en la sesión y no en la
/// vista: cerrar el panel o bloquear la bóveda no la pierde.
struct VaultDraft: Codable, Equatable {
    let original: VaultEntry
    var entry: VaultEntry
    let isNew: Bool

    init(_ entry: VaultEntry, isNew: Bool) {
        original = entry
        self.entry = entry
        self.isNew = isNew
    }

    var hasChanges: Bool { entry != original }
}
