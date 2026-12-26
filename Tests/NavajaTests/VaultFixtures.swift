import CryptoKit
import Foundation
@testable import Navaja

/// Carpetas de una bóveda de mentira: el Mac y iCloud Drive.
struct VaultFolders {
    let root: URL
    let store: VaultStore

    init() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString)", isDirectory: true)
        store = VaultStore(localFolder: root.appendingPathComponent("mac"), iCloudFolder: root.appendingPathComponent("icloud/Navaja"))
        for folder in [store.localFolder, store.iCloudFolder] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
    }

    func setLocalWritable(_ writable: Bool) throws {
        try FileManager.default.setAttributes([.posixPermissions: writable ? 0o700 : 0o500], ofItemAtPath: store.localFolder.path)
    }

    func remove() {
        try? setLocalWritable(true)
        try? FileManager.default.removeItem(at: root)
    }
}

/// El llavero, en memoria. Con `waits` el diálogo de Touch ID se queda abierto hasta `answer()`.
@MainActor
final class MemoryKeyKeeper: VaultKeyKeeper {
    private(set) var key: SymmetricKey?
    var waits = false
    private var dialog: CheckedContinuation<Void, Never>?

    var hasStoredKey: Bool { key != nil }
    var isAsking: Bool { dialog != nil }

    func store(_ key: SymmetricKey) { self.key = key }

    func unlockWithBiometrics() async -> SymmetricKey? {
        if waits { await withCheckedContinuation { dialog = $0 } }
        return key
    }

    func answer() {
        dialog?.resume()
        dialog = nil
    }
}

enum VaultSample {
    static let password = "contraseña de muestra"

    /// Una bóveda escrita por la versión 1.0, con datos inventados: si deja de abrirse, se pierden las de verdad.
    static let version1 = Data("""
    {"version":1,"kdf":"pbkdf2-sha256","iterations":600000,"salt":"AAECAwQFBgcICQoLDA0ODw==","box":"\
    vjtqAHkXNX9rpeii/Cu89nr07NqOIH2Fsc8pMc+STkr+9y9pNOvseEEPdWP+t4eI06Eot4Hk2kzZGAX1cI9PPUz5WdTOCzDuC1mcyZAqQdwB9U\
    Nv8yxO8+81p7O3IZ7kmNuQ7n+TTIU6Qr048NY32shr7qn54sbJSeJ0zE++CGWqhH3S3M+owiNcrI0noT0wgRyzR1EI23XkqKQkHS7OekQoQQrx\
    BavZvThqFPPs74GEMccLRUI0E5Fo/HLWo6pw/g1EyI57WSxfDyFvYuBrx5LfTnyjkAuVXTpqwZ2+uRZq3ZnyoTpJSyhhVyBU0GpKRjBFi613w8\
    Vp//NhAJJPHt2CmPfpKPjei4LVUdeufmObZzBJb6Bh1f6tIB5npCNP9PNDKoAwybhh3HHUhAccIQNq9BiGVC2xo7Wh/805945d5COcGHMGTJ/F\
    HWsYOjr+fNXDLk09/SiNNYu9PZI532wDLF0gPRJNbvbDnIwxCNsopFODi4kNUG1xIc4Wz2B5eH2kJ9d5qxdpueReHU0TICbJa4Z31k8hYssdWz\
    ug5O+lgfgCa4YBKQcsMJvY39+enj6RUzmzi8LbdiZzr3/nDTy5qfTznqCKVSy40rpqLQXUC5sqcA4ETaZ6kxjCmviK4lr5Uw0=\
    "}
    """.utf8)

    /// Un sobre cerrado a mano, para poner otras vueltas, otra versión u otro contenido.
    static func envelope(_ json: Data, password: String = password, iterations: Int = 1000, version: Int = 1) throws -> Data {
        let derivation = VaultCrypto.Derivation(salt: Data("sal de prueba".utf8), iterations: iterations)
        let key = try VaultCrypto.deriveKey(password: password, using: derivation)
        let box = try AES.GCM.seal(json, using: key).combined!
        var envelope = VaultCrypto.Envelope(iterations: iterations, salt: derivation.salt, box: box)
        envelope.version = version
        return try JSONEncoder().encode(envelope)
    }

    static func entry(_ title: String, password: String = "secreta") -> VaultEntry {
        VaultEntry(title: title, link: "", username: "", password: password)
    }
}
