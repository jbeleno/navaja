import CryptoKit
import Foundation
import LocalAuthentication

/// La clave de la bóveda, cerrada con una clave del Secure Enclave que el
/// chip solo usa tras Touch ID (o la contraseña del Mac). Cerrarla no pide
/// nada; abrirla sí, y eso lo exige el chip, no Navaja.
struct EnclaveKeyWrap: Codable {
    /// Referencia cifrada a la clave del chip: solo sirve en este Mac.
    private let enclaveKey: Data
    private let publicKey: Data
    private let box: Data

    static var isAvailable: Bool { SecureEnclave.isAvailable }

    init(_ key: SymmetricKey) throws {
        let enclave = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: Self.accessControl())
        let ephemeral = P256.KeyAgreement.PrivateKey()
        let wrapping = Self.wrappingKey(try ephemeral.sharedSecretFromKeyAgreement(with: enclave.publicKey))
        enclaveKey = enclave.dataRepresentation
        publicKey = ephemeral.publicKey.rawRepresentation
        box = try key.withUnsafeBytes { try AES.GCM.seal($0, using: wrapping) }.combined!
    }

    /// Con `context` ya autorizado no vuelve a preguntar.
    func open(with context: LAContext) throws -> SymmetricKey {
        let enclave = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: enclaveKey, authenticationContext: context)
        let shared = try enclave.sharedSecretFromKeyAgreement(with: P256.KeyAgreement.PublicKey(rawRepresentation: publicKey))
        return SymmetricKey(data: try AES.GCM.open(AES.GCM.SealedBox(combined: box), using: Self.wrappingKey(shared)))
    }

    static func accessControl() throws -> SecAccessControl {
        var error: Unmanaged<CFError>?
        guard let control = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, [.privateKeyUsage, .userPresence], &error
        ) else { throw error!.takeRetainedValue() as Error }
        return control
    }

    private static func wrappingKey(_ secret: SharedSecret) -> SymmetricKey {
        secret.hkdfDerivedSymmetricKey(using: SHA256.self, salt: Data(), sharedInfo: Data("navaja.boveda".utf8), outputByteCount: 32)
    }
}
