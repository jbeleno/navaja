import AppKit
import CryptoKit

/// Estado de la bóveda en memoria: bloqueada o abierta, y sus fichas.
/// Al bloquear se olvidan la clave y las fichas descifradas; lo que se
/// estuviera editando queda cifrado en memoria hasta volver a abrirla.
@MainActor
final class VaultSession: ObservableObject {
    enum State: Equatable {
        case needsSetup
        /// Hay una bóveda guardada que ahora mismo no se puede leer.
        case unreadable
        case locked
        case unlocked
    }

    @Published private(set) var state: State
    @Published private(set) var entries: [VaultEntry] = []
    @Published var lastError: String?
    /// Aparte: que una exportación salga bien no quiere decir que la copia de iCloud también.
    @Published var exportError: String?
    /// La ficha que se está creando o editando.
    @Published var draft: VaultDraft?

    let store: VaultStore
    private let keyKeeper: any VaultKeyKeeper
    private var key: SymmetricKey?
    private var derivation = VaultCrypto.Derivation.new()
    /// El fichero del que salen las fichas de ahora.
    private var opened: Data?
    private var sealedDraft: Data?
    private var lockTask: Task<Void, Never>?
    private var lastUse = Date()
    private var isAskingBiometrics = false
    /// Sin usarla este tiempo se bloquea sola, con el panel abierto o cerrado.
    private let autoLockAfter: TimeInterval
    private var timeUntilAutoLock: TimeInterval { autoLockAfter - Date().timeIntervalSince(lastUse) }

    init(store: VaultStore, keyKeeper: any VaultKeyKeeper, autoLockAfter: TimeInterval = 5 * 60,
         systemEvents: NotificationCenter = DistributedNotificationCenter.default()) {
        self.autoLockAfter = autoLockAfter
        self.store = store
        self.keyKeeper = keyKeeper
        state = Self.state(for: store.presence)
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.lock() }
            }
        }
        // Bloquear el Mac (⌃⌘Q) no siempre duerme la pantalla, p. ej. con «mantener despierto».
        systemEvents.addObserver(
            forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.lock() }
        }
    }

    private static func state(for presence: VaultStore.Presence) -> State {
        switch presence {
        case .none: .needsSetup
        case .readable: .locked
        case .unreadable: .unreadable
        }
    }

    /// Vuelve a mirar el disco: iCloud puede haber bajado la copia después.
    func refreshPresence() {
        guard state == .needsSetup || state == .unreadable else { return }
        state = Self.state(for: store.presence)
        if state == .unreadable { store.requestDownload() }
    }

    var canUseBiometrics: Bool { keyKeeper.hasStoredKey }
    var restoresFromICloud: Bool { store.existsOnlyInICloud }

    func create(password: String) async {
        // Nunca encima de una bóveda que ya exista: iCloud puede bajarla mientras se saca la clave.
        refreshPresence()
        guard state == .needsSetup else { return }
        let derivation = VaultCrypto.Derivation.new()
        guard let key = await deriveKey(password: password, using: derivation) else { return }
        refreshPresence()
        guard state == .needsSetup, persist([], key: key, derivation: derivation) else { return }
        keyKeeper.store(key)
        becomeUnlocked(with: [], key: key, derivation: derivation)
    }

    func unlock(password: String) async {
        guard state == .locked, let envelope = store.loadEnvelope(),
              let key = await deriveKey(password: password, using: envelope.derivation) else { return }
        open(with: key, wrongKeyMessage: "Contraseña incorrecta") { keyKeeper.store(key) }
    }

    func unlockWithBiometrics() async {
        // El panel lo pide al abrirse y el botón también: un solo diálogo a la vez.
        guard !isAskingBiometrics, state == .locked else { return }
        isAskingBiometrics = true
        defer { isAskingBiometrics = false }
        guard let key = await keyKeeper.unlockWithBiometrics() else { return }
        open(with: key, wrongKeyMessage: "Touch ID guarda la clave de otra bóveda: usa la contraseña maestra")
    }

    private func deriveKey(password: String, using derivation: VaultCrypto.Derivation) async -> SymmetricKey? {
        let key = await Task.detached(priority: .userInitiated) {
            try? VaultCrypto.deriveKey(password: password, using: derivation)
        }.value
        if key == nil { lastError = "No se pudo calcular la clave" }
        return key
    }

    /// Mientras se sacaba la clave o se esperaba a Touch ID pudo abrirse por
    /// el otro camino: reabrirla repondría fichas viejas encima de las nuevas.
    private func open(with key: SymmetricKey, wrongKeyMessage: String, then rememberKey: () -> Void = {}) {
        guard state == .locked, let envelope = store.loadEnvelope() else { return }
        opened = store.localData
        do {
            becomeUnlocked(with: try VaultCrypto.open(envelope, key: key), key: key, derivation: envelope.derivation)
            lastError = nil
            rememberKey()
            // Si venía de iCloud (Mac nuevo), se crea la copia local.
            if store.existsOnlyInICloud { persist(entries, key: key, derivation: derivation) }
        } catch VaultCrypto.Failure.damagedContent {
            lastError = "La contraseña es buena, pero el contenido está dañado o es de una Navaja más nueva"
        } catch {
            lastError = wrongKeyMessage
        }
    }

    private func becomeUnlocked(with entries: [VaultEntry], key: SymmetricKey, derivation: VaultCrypto.Derivation) {
        self.entries = Self.sorted(entries)
        self.key = key
        self.derivation = derivation
        state = .unlocked
        draft = sealedDraft.flatMap { try? VaultCrypto.openDraft($0, key: key) }
        sealedDraft = nil
        startAutoLock()
    }

    func lock() {
        lockTask?.cancel()
        if let key, let draft { sealedDraft = try? VaultCrypto.seal(draft, key: key) }
        draft = nil
        key = nil
        entries = []
        exportError = nil
        if state == .unlocked { state = .locked }
    }

    func noteUse() {
        lastUse = Date()
    }

    private func startAutoLock() {
        noteUse()
        lockTask?.cancel()
        lockTask = Task { [weak self] in
            while !Task.isCancelled, let remaining = self?.timeUntilAutoLock {
                guard remaining > 0 else { self?.lock(); return }
                try? await Task.sleep(for: .seconds(remaining))
            }
        }
    }

    /// Devuelve false si no se pudo escribir: la bóveda sigue como estaba.
    func save(_ entry: VaultEntry) -> Bool {
        var updated = entry
        updated.updatedAt = Date()
        return commit(Self.sorted(entries.filter { $0.id != entry.id } + [updated]))
    }

    @discardableResult
    func delete(_ entry: VaultEntry) -> Bool {
        commit(entries.filter { $0.id != entry.id })
    }

    private func commit(_ updated: [VaultEntry]) -> Bool {
        guard let key, persist(updated, key: key, derivation: derivation) else { return false }
        entries = updated
        return true
    }

    private static func sorted(_ entries: [VaultEntry]) -> [VaultEntry] {
        entries.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    @discardableResult
    private func persist(_ entries: [VaultEntry], key: SymmetricKey, derivation: VaultCrypto.Derivation) -> Bool {
        exportError = nil
        guard let data = try? VaultCrypto.seal(entries, key: key, derivation: derivation) else {
            lastError = "No se pudo cifrar la bóveda"
            return false
        }
        do {
            lastError = switch try store.save(data, replacing: opened) {
            case .updated: nil
            case .updatedKeepingAnother: "Guardada. En iCloud había otra versión: está en Navaja/copias"
            case .failed: "Guardada en el Mac, pero falló la copia de iCloud"
            }
            opened = data
            return true
        } catch is VaultStore.ChangedOnDisk {
            lastError = "No guardado: la bóveda cambió en el disco. Bloquéala y ábrela"
            return false
        } catch {
            lastError = "No se pudo guardar la bóveda"
            return false
        }
    }
}
