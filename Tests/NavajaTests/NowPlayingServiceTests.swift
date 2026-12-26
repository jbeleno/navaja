import AppKit
import XCTest
@testable import Navaja

/// Sin reproductores ni red: las canciones se le dan hechas y la carátula sale de un fichero.
@MainActor
final class NowPlayingServiceTests: XCTestCase {
    private func track(_ title: String, artwork: URL? = nil) -> NowPlayingService.Track {
        .init(player: .spotify, isPlaying: false, title: title, artist: "b", album: "c", artworkURL: artwork, position: 0, duration: 60)
    }

    func testASongWithoutArtworkDoesNotKeepThePreviousOne() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-\(UUID().uuidString).gif")
        try SampleSprite.gif.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let music = NowPlayingService()
        music.apply(track("con carátula", artwork: file), denied: false)
        try await eventually { music.artwork != nil }
        // Spotify avisa del cambio antes de saber su carátula: hasta entonces no parpadea.
        music.apply(track("archivo local"), denied: false, isArtworkPending: true)
        XCTAssertNotNil(music.artwork)
        music.apply(track("archivo local"), denied: false)
        XCTAssertNil(music.artwork)
    }
}
