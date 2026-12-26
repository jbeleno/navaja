import CryptoKit
import LocalAuthentication
import XCTest
@testable import Navaja

final class VaultTests: XCTestCase {
    func testPresence() throws {
        let folders = try VaultFolders()
        defer { folders.remove() }
        let store = folders.store
        XCTAssertEqual(store.presence, .none)

        try Data().write(to: store.iCloudFolder.appendingPathComponent(".boveda.navaja.icloud"))
        XCTAssertEqual(store.presence, .unreadable)

        try Data("roto".utf8).write(to: store.iCloudURL)
        XCTAssertEqual(store.presence, .unreadable)

        try VaultCrypto.seal([], key: SymmetricKey(size: .bits256), derivation: .new()).write(to: store.iCloudURL)
        XCTAssertEqual(store.presence, .readable)
    }

    /// La de iCloud puede ser de otro Mac o ir por detrás.
    func testTheOneInThisMacGoesFirst() throws {
        let folders = try VaultFolders()
        defer { folders.remove() }
        try VaultSample.envelope(Data("[]".utf8), iterations: 1000).write(to: folders.store.localURL)
        try VaultSample.envelope(Data("[]".utf8), iterations: 2000).write(to: folders.store.iCloudURL)
        XCTAssertEqual(folders.store.loadEnvelope()?.iterations, 1000)
    }

    func testOnlyTheOldestDailyCopiesAreDeleted() throws {
        let folders = try VaultFolders()
        defer { folders.remove() }
        let copies = folders.store.iCloudFolder.appendingPathComponent("copias")
        try FileManager.default.createDirectory(at: copies, withIntermediateDirectories: true)
        let days = (10...29).map { "boveda-2026-11-\($0).navaja" }
        for name in days + ["otra-boveda-1.navaja"] { try Data("x".utf8).write(to: copies.appendingPathComponent(name)) }
        XCTAssertEqual(try folders.store.save(Data("nueva".utf8), replacing: nil), .updated)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: copies.path).sorted(),
                       days.suffix(14) + [VaultStore.dailyCopyName(for: Date()), "otra-boveda-1.navaja"])
    }

    func testKeyDerivationMatchesPublishedVectors() throws {
        func hex(iterations: Int) throws -> String {
            let key = try VaultCrypto.deriveKey(password: "password", using: .init(salt: Data("salt".utf8), iterations: iterations))
            return key.withUnsafeBytes { $0.map { String(format: "%02x", $0) }.joined() }
        }
        XCTAssertEqual(try hex(iterations: 1), "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b")
        XCTAssertEqual(try hex(iterations: 4096), "c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a")
    }

    func testDailyCopyUsesLocalDay() throws {
        let bogota = try XCTUnwrap(TimeZone(identifier: "America/Bogota"))
        // 29-nov 19:58 en Bogotá, ya 30-nov en UTC.
        let date = try Date("2026-11-30T00:58:00Z", strategy: .iso8601)
        XCTAssertEqual(VaultStore.dailyCopyName(for: date, timeZone: bogota), "boveda-2026-11-29.navaja")
    }

    func testDraftSurvivesLockOnlyWithItsKey() throws {
        let key = SymmetricKey(size: .bits256)
        var draft = VaultDraft(.empty(), isNew: true)
        XCTAssertFalse(draft.hasChanges)
        draft.entry.title = "Banco"
        XCTAssertTrue(draft.hasChanges)

        let sealed = try VaultCrypto.seal(draft, key: key)
        XCTAssertEqual(try VaultCrypto.openDraft(sealed, key: key), draft)
        XCTAssertThrowsError(try VaultCrypto.openDraft(sealed, key: SymmetricKey(size: .bits256)))
    }

    func testEnclaveRefusesWithoutUserPresence() throws {
        try XCTSkipUnless(EnclaveKeyWrap.isAvailable)
        let key = SymmetricKey(size: .bits256)
        let wrapped: EnclaveKeyWrap
        do { wrapped = try EnclaveKeyWrap(key) } catch let error as NSError where error.code == Int(errSecInteractionNotAllowed) {
            throw XCTSkip("Con el Mac bloqueado el chip no crea estas claves")
        }
        let data = try JSONEncoder().encode(wrapped)
        XCTAssertNil(data.range(of: Data(key.withUnsafeBytes { Data($0) }.base64EncodedString().utf8)))

        let context = LAContext()
        context.interactionNotAllowed = true
        XCTAssertThrowsError(try JSONDecoder().decode(EnclaveKeyWrap.self, from: data).open(with: context))
    }
}
