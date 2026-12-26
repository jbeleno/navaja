import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// Dónde queda la clave para abrir la bóveda con Touch ID.
@MainActor
protocol VaultKeyKeeper {
    var hasStoredKey: Bool { get }
    func store(_ key: SymmetricKey)
    /// Pide Touch ID y, si pasa, devuelve la clave.
    func unlockWithBiometrics() async -> SymmetricKey?
}

/// Desbloqueo con Touch ID: tras la primera vez con la contraseña maestra,
/// la clave derivada queda en el llavero de macOS cerrada con el Secure
/// Enclave (`EnclaveKeyWrap`): lo que hay en el llavero no sirve sin la huella.
struct VaultKeychain: VaultKeyKeeper {
    private let service = "com.jesusbeleno.navaja.vault"
    private let account = "vault-key"

    var hasStoredKey: Bool {
        var query = baseQuery
        query[kSecReturnData as String] = false
        return SecItemCopyMatching(query as CFDictionary, nil) == errSecSuccess
    }

    /// Sin Secure Enclave no se guarda: esa bóveda se abre solo con la contraseña.
    func store(_ key: SymmetricKey) {
        guard EnclaveKeyWrap.isAvailable, let wrapped = try? EnclaveKeyWrap(key) else { return }
        write(wrapped)
    }

    /// Actualiza en el sitio: si falla, sigue estando la clave de antes.
    private func write(_ wrapped: EnclaveKeyWrap) {
        guard let data = try? JSONEncoder().encode(wrapped) else { return }
        let status = SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard status == errSecItemNotFound else { return }
        var item = baseQuery
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    func unlockWithBiometrics() async -> SymmetricKey? {
        guard let data = read() else { return nil }
        let context = LAContext()
        context.localizedCancelTitle = "Usar contraseña"
        guard let control = try? EnclaveKeyWrap.accessControl(),
              (try? await context.evaluateAccessControl(control, operation: .useKeyKeyExchange, localizedReason: "abrir la bóveda de Navaja")) == true
        else { return nil }
        if let wrapped = try? JSONDecoder().decode(EnclaveKeyWrap.self, from: data) {
            return try? wrapped.open(with: context)
        }
        guard data.count == 32 else { return nil }
        let key = SymmetricKey(data: data)
        // Las versiones anteriores la guardaban sin cerrar. Se cambia solo
        // tras comprobar que la nueva se abre: quien no recuerde la
        // contraseña maestra depende de esta copia.
        if let wrapped = try? EnclaveKeyWrap(key), (try? wrapped.open(with: context)) == key { write(wrapped) }
        return key
    }

    private func read() -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }
}
