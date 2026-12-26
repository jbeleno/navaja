import CryptoKit
import XCTest
@testable import Navaja

/// El ciclo de la bóveda entero en carpetas temporales: crear, bloquear, abrir y guardar.
@MainActor
final class VaultSessionTests: XCTestCase {
    private var folders: VaultFolders!
    private var keyKeeper: MemoryKeyKeeper!

    override func setUp() async throws {
        folders = try VaultFolders()
        keyKeeper = MemoryKeyKeeper()
    }

    override func tearDown() async throws { folders.remove() }

    private func session() -> VaultSession { VaultSession(store: folders.store, keyKeeper: keyKeeper) }

    private func created(with titles: String...) async -> VaultSession {
        let session = session()
        await session.create(password: VaultSample.password)
        for title in titles { _ = session.save(VaultSample.entry(title)) }
        return session
    }

    // MARK: - Ciclo

    func testCreateSaveLockAndReopen() async throws {
        let first = await created(with: "Wi-Fi", "banco")
        XCTAssertEqual(first.state, .unlocked)
        XCTAssertEqual(first.entries.map(\.title), ["banco", "Wi-Fi"])
        first.lock()
        XCTAssertEqual(first.state, .locked)
        XCTAssertTrue(first.entries.isEmpty)

        let second = session()
        XCTAssertEqual(second.state, .locked)
        await second.unlock(password: "otra cualquiera")
        XCTAssertEqual(second.state, .locked)
        XCTAssertEqual(second.lastError, "Contraseña incorrecta")
        await second.unlock(password: VaultSample.password)
        XCTAssertEqual(second.state, .unlocked)
        XCTAssertNil(second.lastError)
        XCTAssertEqual(second.entries.map(\.title), ["banco", "Wi-Fi"])

        second.delete(try XCTUnwrap(second.entries.first))
        second.lock()
        await second.unlockWithBiometrics()
        XCTAssertEqual(second.entries.map(\.title), ["Wi-Fi"])
    }

    func testEverySaveUpdatesTheICloudCopies() async throws {
        _ = await created(with: "Wi-Fi")
        let local = try Data(contentsOf: folders.store.localURL)
        XCTAssertEqual(try Data(contentsOf: folders.store.iCloudURL), local)
        let daily = folders.store.iCloudFolder.appendingPathComponent("copias/\(VaultStore.dailyCopyName(for: Date()))")
        XCTAssertEqual(try Data(contentsOf: daily), local)
        XCTAssertEqual(try copies(startingWith: "").map(\.lastPathComponent), [daily.lastPathComponent])
        XCTAssertNil(local.range(of: Data("Wi-Fi".utf8)))
    }

    func testNewMacRestoresFromICloud() async throws {
        let old = await created(with: "Wi-Fi")
        old.lock()
        try FileManager.default.removeItem(at: folders.store.localURL)

        let new = session()
        XCTAssertTrue(new.restoresFromICloud)
        await new.unlock(password: VaultSample.password)
        XCTAssertEqual(new.entries.map(\.title), ["Wi-Fi"])
        XCTAssertFalse(new.restoresFromICloud)
    }

    func testDraftComesBackAfterLocking() async {
        let session = await created()
        session.draft = VaultDraft(VaultSample.entry("A medias"), isNew: true)
        session.lock()
        XCTAssertNil(session.draft)
        await session.unlock(password: VaultSample.password)
        XCTAssertEqual(session.draft?.entry.title, "A medias")
    }

    func testOpensVaultFromVersion1() async throws {
        try VaultSample.version1.write(to: folders.store.localURL)
        let session = session()
        await session.unlock(password: VaultSample.password)
        XCTAssertEqual(session.entries.map(\.title), ["Banco de prueba", "Wi-Fi"])
        XCTAssertEqual(session.entries.first?.password, "ñandú-€-42")
        XCTAssertEqual(session.entries.first?.blocks.map(\.text), ["PIN inventado: 0000\nsegunda línea"])
    }

    func testLocksItselfWhenNotUsed() async throws {
        let session = VaultSession(store: folders.store, keyKeeper: keyKeeper, autoLockAfter: 0.3)
        await session.create(password: VaultSample.password)
        try await Task.sleep(for: .seconds(0.2))
        session.noteUse()
        try await Task.sleep(for: .seconds(0.2))
        XCTAssertEqual(session.state, .unlocked)
        try await Task.sleep(for: .seconds(0.3))
        XCTAssertEqual(session.state, .locked)
        XCTAssertTrue(session.entries.isEmpty)
    }

    func testLockingForgetsTheKey() async throws {
        let session = await created(with: "Wi-Fi")
        let before = folders.store.localData
        session.lock()
        XCTAssertFalse(session.save(VaultSample.entry("Sin clave")))
        XCTAssertEqual(folders.store.localData, before)
    }

    func testLocksWhenTheMacSleepsOrIsLocked() async throws {
        // Los avisos de otras apps llegarían a la Navaja de verdad: aquí van por un centro aparte.
        let systemEvents = NotificationCenter()
        let session = VaultSession(store: folders.store, keyKeeper: keyKeeper, systemEvents: systemEvents)
        await session.create(password: VaultSample.password)
        let workspace = NSWorkspace.shared.notificationCenter
        for (center, name) in [(workspace, NSWorkspace.screensDidSleepNotification), (workspace, NSWorkspace.willSleepNotification),
                               (systemEvents, .init("com.apple.screenIsLocked"))] {
            await session.unlock(password: VaultSample.password)
            XCTAssertEqual(session.state, .unlocked)
            center.post(name: name, object: nil)
            try await eventually { session.state == .locked }
        }
    }

    // MARK: - No perder datos

    func testSavingKeepsTheIterationsOfTheFile() async throws {
        try VaultSample.envelope(JSONEncoder().encode([VaultSample.entry("Vieja")]), iterations: 1000).write(to: folders.store.localURL)
        let first = session()
        await first.unlock(password: VaultSample.password)
        _ = first.save(VaultSample.entry("Nueva"))
        first.lock()
        await first.unlock(password: VaultSample.password)
        XCTAssertEqual(first.entries.map(\.title), ["Nueva", "Vieja"])
    }

    func testLateTouchIDDoesNotBringBackOldEntries() async {
        let session = await created(with: "Vieja")
        session.lock()
        keyKeeper.waits = true
        let dialog = Task { await session.unlockWithBiometrics() }
        while !keyKeeper.isAsking { await Task.yield() }
        await session.unlock(password: VaultSample.password)
        _ = session.save(VaultSample.entry("Nueva"))
        keyKeeper.answer()
        await dialog.value
        XCTAssertEqual(session.entries.map(\.title), ["Nueva", "Vieja"])
    }

    func testFailedSaveKeepsWhatWasThere() async throws {
        let session = await created(with: "Vieja")
        try folders.setLocalWritable(false)
        _ = session.save(VaultSample.entry("Nueva"))
        XCTAssertEqual(session.entries.map(\.title), ["Vieja"])
        XCTAssertEqual(session.lastError, "No se pudo guardar la bóveda")
        session.delete(session.entries[0])
        XCTAssertEqual(session.entries.map(\.title), ["Vieja"])
    }

    func testCreateIsNotUnlockedIfItCouldNotBeWritten() async throws {
        try folders.setLocalWritable(false)
        let session = await created()
        XCTAssertEqual(session.state, .needsSetup)
        XCTAssertFalse(keyKeeper.hasStoredKey)
        XCTAssertEqual(session.lastError, "No se pudo guardar la bóveda")
    }

    func testCreateDoesNotOverwriteACopyThatArrivesMeanwhile() async throws {
        let session = session()
        let creation = Task { await session.create(password: "una contraseña nueva") }
        await Task.yield()
        try VaultSample.version1.write(to: folders.store.iCloudURL)
        await creation.value
        XCTAssertEqual(try Data(contentsOf: folders.store.iCloudURL), VaultSample.version1)
        XCTAssertEqual(session.state, .locked)
    }

    // MARK: - Ficheros raros

    func testImpossibleIterationsAreUnreadableNotACrash() throws {
        for iterations in ["-1", "0", "99999999999"] {
            let json = #"{"version":1,"kdf":"pbkdf2-sha256","iterations":\#(iterations),"salt":"AAEC","box":"AAEC"}"#
            try Data(json.utf8).write(to: folders.store.localURL)
            XCTAssertEqual(folders.store.presence, .unreadable, iterations)
        }
    }

    func testVaultFromANewerVersionIsUnreadable() throws {
        try VaultSample.envelope(Data("[]".utf8), version: 2).write(to: folders.store.localURL)
        XCTAssertEqual(session().state, .unreadable)
    }

    /// La del Mac no se puede leer y se abre la de iCloud: al guardar, la del Mac no se pisa.
    func testAnUnreadableLocalVaultIsKeptAside() async throws {
        let first = await created(with: "Wi-Fi")
        first.lock()
        let unreadable = Data("escrita por otra versión".utf8)
        try unreadable.write(to: folders.store.localURL)
        let second = session()
        await second.unlock(password: VaultSample.password)
        XCTAssertEqual(second.entries.map(\.title), ["Wi-Fi"])
        XCTAssertTrue(second.save(VaultSample.entry("Otra")))
        XCTAssertTrue(second.save(VaultSample.entry("Y otra")))
        let aside = try FileManager.default.contentsOfDirectory(at: folders.store.localFolder, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("boveda-ilegible-") }
        XCTAssertEqual(try aside.map { try Data(contentsOf: $0) }, [unreadable])
        XCTAssertEqual(folders.store.presence, .readable)
    }

    /// Dos Macs con la misma bóveda: guardar en uno no se lleva lo que el otro dejó en iCloud.
    func testWhatAnotherMacLeftInICloudIsKeptAside() async throws {
        let here = await created(with: "Común")
        XCTAssertNil(here.lastError)
        let otherMac = VaultStore(localFolder: folders.root.appendingPathComponent("otro mac"), iCloudFolder: folders.store.iCloudFolder)
        let there = VaultSession(store: otherMac, keyKeeper: MemoryKeyKeeper())
        await there.unlock(password: VaultSample.password)
        XCTAssertNil(there.lastError)
        XCTAssertTrue(there.save(VaultSample.entry("Del otro Mac")))
        XCTAssertNil(there.lastError)

        XCTAssertTrue(here.save(VaultSample.entry("De este")))
        XCTAssertEqual(here.lastError, "Guardada. En iCloud había otra versión: está en Navaja/copias")
        XCTAssertTrue(here.save(VaultSample.entry("De este también")))
        XCTAssertNil(here.lastError)

        let aside = try copies(startingWith: "otra-boveda-")
        XCTAssertEqual(aside.count, 1)
        let kept = try XCTUnwrap(aside.first)
        try FileManager.default.createDirectory(at: folders.root.appendingPathComponent("rescate"), withIntermediateDirectories: true)
        let rescue = VaultStore(localFolder: folders.root.appendingPathComponent("rescate"), iCloudFolder: folders.root.appendingPathComponent("sin iCloud/Navaja"))
        try FileManager.default.copyItem(at: kept, to: rescue.localURL)
        let rescued = VaultSession(store: rescue, keyKeeper: MemoryKeyKeeper())
        await rescued.unlock(password: VaultSample.password)
        XCTAssertEqual(rescued.entries.map(\.title), ["Común", "Del otro Mac"])
    }

    /// Bóveda nueva con iCloud Drive apagado; al encenderlo aparece la de siempre.
    func testAnOlderVaultThatShowsUpInICloudIsKeptAside() async throws {
        let icloud = folders.root.appendingPathComponent("icloud")
        try FileManager.default.removeItem(at: icloud)
        let session = await created()
        try FileManager.default.createDirectory(at: folders.store.iCloudFolder, withIntermediateDirectories: true)
        try VaultSample.version1.write(to: folders.store.iCloudURL)
        XCTAssertTrue(session.save(VaultSample.entry("Nueva")))
        XCTAssertEqual(try copies(startingWith: "otra-boveda-").map { try Data(contentsOf: $0) }, [VaultSample.version1])
        XCTAssertEqual(try Data(contentsOf: folders.store.iCloudURL), try Data(contentsOf: folders.store.localURL))
    }

    /// Dos Navajas abiertas a la vez, la instalada y otra recién compilada.
    func testDoesNotSaveOverWhatAnotherNavajaSaved() async throws {
        let first = await created(with: "Común")
        let second = session()
        await second.unlock(password: VaultSample.password)
        XCTAssertTrue(second.save(VaultSample.entry("De la segunda")))
        first.draft = VaultDraft(VaultSample.entry("De la primera"), isNew: true)
        XCTAssertFalse(first.save(VaultSample.entry("De la primera")))
        XCTAssertEqual(first.lastError, "No guardado: la bóveda cambió en el disco. Bloquéala y ábrela")

        first.lock()
        await first.unlock(password: VaultSample.password)
        XCTAssertEqual(first.entries.map(\.title), ["Común", "De la segunda"])
        XCTAssertTrue(first.save(try XCTUnwrap(first.draft?.entry)))
        XCTAssertEqual(first.entries.map(\.title), ["Común", "De la primera", "De la segunda"])
    }

    private func copies(startingWith prefix: String) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: folders.store.iCloudFolder.appendingPathComponent("copias"), includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix(prefix) }
    }

    func testContentItDoesNotUnderstandIsNotAWrongPassword() async throws {
        try VaultSample.envelope(Data(#"{"otra":"cosa"}"#.utf8)).write(to: folders.store.localURL)
        let session = session()
        await session.unlock(password: VaultSample.password)
        XCTAssertEqual(session.state, .locked)
        XCTAssertEqual(session.lastError, "La contraseña es buena, pero el contenido está dañado o es de una Navaja más nueva")
    }

    func testTouchIDKeyFromAnotherVaultAsksForThePassword() async {
        let session = await created(with: "Wi-Fi")
        session.lock()
        keyKeeper.store(SymmetricKey(size: .bits256))
        await session.unlockWithBiometrics()
        XCTAssertEqual(session.state, .locked)
        XCTAssertEqual(session.lastError, "Touch ID guarda la clave de otra bóveda: usa la contraseña maestra")
    }

    func testWithoutICloudDriveItSaysThereIsNoCopy() async throws {
        try FileManager.default.removeItem(at: folders.root.appendingPathComponent("icloud"))
        let session = await created(with: "Wi-Fi")
        XCTAssertEqual(session.entries.map(\.title), ["Wi-Fi"])
        XCTAssertEqual(session.lastError, "Guardada en el Mac, pero falló la copia de iCloud")
        XCTAssertFalse(FileManager.default.fileExists(atPath: folders.store.iCloudFolder.path))
        // La copia legible tampoco crea la carpeta: después parecería que las copias van bien.
        XCTAssertFalse(session.exportReadableCopy())
        XCTAssertEqual(session.exportError, "iCloud Drive está apagado: no hay dónde dejar la copia legible")
        // Lo que pase al guardar después es más nuevo.
        _ = session.save(VaultSample.entry("Banco"))
        XCTAssertNil(session.exportError)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folders.store.iCloudFolder.path))
        try FileManager.default.createDirectory(at: folders.root.appendingPathComponent("icloud"), withIntermediateDirectories: true)
        XCTAssertTrue(session.exportReadableCopy())
        XCTAssertNil(session.exportError)
        XCTAssertEqual(session.lastError, "Guardada en el Mac, pero falló la copia de iCloud")
    }
}
