import CommonCrypto
import CryptoKit
import Foundation

/// Cifrado de la bóveda.
/// - Clave: PBKDF2-SHA256 sobre la contraseña maestra con una sal aleatoria.
///   Es lento a propósito (600 000 vueltas, la cifra que recomienda OWASP)
///   para que probar contraseñas a ciegas sea carísimo.
/// - Datos: AES-256-GCM, que además detecta si el archivo se ha alterado.
enum VaultCrypto {
    /// Lo que hace falta, además de la contraseña, para volver a sacar la misma clave.
    struct Derivation: Equatable, Sendable {
        let salt: Data
        let iterations: Int

        static func new() -> Derivation {
            Derivation(salt: Data((0..<16).map { _ in UInt8.random(in: 0...255) }), iterations: 600_000)
        }
    }

    /// Lo que se escribe en disco: nada de esto revela el contenido.
    struct Envelope: Codable, Sendable {
        var version = 1
        var kdf = "pbkdf2-sha256"
        var iterations: Int
        var salt: Data
        var box: Data

        var derivation: Derivation { Derivation(salt: salt, iterations: iterations) }

        /// Un fichero dañado puede traer cualquier número: el tope son unos segundos de cálculo.
        var isSupported: Bool {
            version == 1 && kdf == "pbkdf2-sha256" && (1...10_000_000).contains(iterations)
        }
    }

    enum Failure: Error {
        case wrongKey
        case damagedContent
        case keyDerivation
    }

    static func deriveKey(password: String, using derivation: Derivation) throws -> SymmetricKey {
        var password = password
        var derived = [UInt8](repeating: 0, count: 32)
        defer { memset_s(&derived, derived.count, 0, derived.count) }
        let status = password.withUTF8 { passwordBytes in
            passwordBytes.withMemoryRebound(to: CChar.self) { passwordChars in
                derivation.salt.withUnsafeBytes { salt in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordChars.baseAddress, passwordChars.count,
                        salt.bindMemory(to: UInt8.self).baseAddress, salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), UInt32(derivation.iterations),
                        &derived, derived.count
                    )
                }
            }
        }
        guard status == kCCSuccess else { throw Failure.keyDerivation }
        return SymmetricKey(data: derived)
    }

    static func seal(_ entries: [VaultEntry], key: SymmetricKey, derivation: Derivation) throws -> Data {
        let envelope = Envelope(iterations: derivation.iterations, salt: derivation.salt, box: try box(entries, key: key))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(envelope)
    }

    static func open(_ envelope: Envelope, key: SymmetricKey) throws -> [VaultEntry] {
        try unbox([VaultEntry].self, from: envelope.box, key: key)
    }

    /// Una ficha a medias, para guardarla cifrada en memoria mientras la bóveda está bloqueada.
    static func seal(_ draft: VaultDraft, key: SymmetricKey) throws -> Data { try box(draft, key: key) }

    static func openDraft(_ box: Data, key: SymmetricKey) throws -> VaultDraft {
        try unbox(VaultDraft.self, from: box, key: key)
    }

    private static func box(_ value: some Encodable, key: SymmetricKey) throws -> Data {
        var plain = try JSONEncoder().encode(value)
        defer { plain.resetBytes(in: plain.indices) }
        return try AES.GCM.seal(plain, using: key).combined!
    }

    private static func unbox<Value: Decodable>(_ type: Value.Type, from box: Data, key: SymmetricKey) throws -> Value {
        guard var plain = try? AES.GCM.open(AES.GCM.SealedBox(combined: box), using: key) else { throw Failure.wrongKey }
        defer { plain.resetBytes(in: plain.indices) }
        guard let value = try? JSONDecoder().decode(type, from: plain) else { throw Failure.damagedContent }
        return value
    }
}
