import XCTest
@testable import Navaja

/// macOS manda el aviso de temperatura desde un hilo de fondo; quien lo oye
/// vive en el principal. Si alguno lo atiende sin saltar de hilo, la app se cierra.
@MainActor
final class BackgroundNoticeTests: XCTestCase {
    func testThermalNoticeFromBackgroundThread() async throws {
        let store = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-avisos-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: store) }
        let keepAwake = KeepAwake(power: PowerStatus { PowerReading(isPluggedIn: false, percent: 64, minutesLeft: 190) })
        let senses = MascotSenses(music: NowPlayingService(), keepAwake: keepAwake, history: ClipboardHistory(store: ClipStore(root: store)))

        await Task.detached {
            XCTAssertFalse(Thread.isMainThread)
            NotificationCenter.default.post(name: ProcessInfo.thermalStateDidChangeNotification, object: nil)
        }.value
        try await Task.sleep(for: .milliseconds(100))

        XCTAssertFalse(keepAwake.isActive)
        withExtendedLifetime(senses) {}
    }
}
