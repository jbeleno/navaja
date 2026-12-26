import XCTest
@testable import Navaja

@MainActor
final class MeasurementTests: XCTestCase {
    /// Un `networkQuality` de mentira.
    private func tool(_ script: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("navaja-red-\(UUID().uuidString).sh")
        try Data("#!/bin/sh\n\(script)\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func run(_ test: SpeedTest, seconds: Double = 5) async throws -> SpeedTest.State {
        test.run(network: NetworkStatus())
        let limit = Date().addingTimeInterval(seconds)
        while test.isRunning, Date() < limit { try await Task.sleep(for: .milliseconds(20)) }
        let state = test.state
        test.cancel()
        return state
    }

    func testSpeedTestReadsAnAnswerBiggerThanThePipe() async throws {
        let script = #"printf '{"dl_throughput":250000000,"ul_throughput":12500000,"responsiveness":640,"base_rtt":18.5,"relleno":"'; head -c 200000 /dev/zero | tr '\0' x; printf '"}'"#
        guard case let .done(result) = try await run(SpeedTest(tool: try tool(script))) else { return XCTFail("No terminó") }
        XCTAssertEqual(result.downloadMbps, 250)
        XCTAssertEqual(result.uploadMbps, 12.5)
        XCTAssertEqual(result.responsivenessLabel, "Normal")
        XCTAssertEqual(result.idleLatencyMs, 18.5)
    }

    func testSpeedTestFailuresAndCancel() async throws {
        guard case .failed = try await run(SpeedTest(tool: try tool("exit 1"))) else { return XCTFail("Debía fallar") }
        guard case .failed = try await run(SpeedTest(tool: try tool("echo nada"))) else { return XCTFail("Debía fallar") }
        guard case .failed = try await run(SpeedTest(tool: URL(fileURLWithPath: "/no/existe"))) else { return XCTFail("Debía fallar") }

        let slow = SpeedTest(tool: try tool("exec sleep 30"))
        slow.run(network: NetworkStatus())
        XCTAssertTrue(slow.isRunning)
        slow.cancel()
        try await Task.sleep(for: .milliseconds(300))
        guard case .idle = slow.state else { return XCTFail("Cancelar vuelve al principio") }
    }

    func testWithPhoneDataTheFirstClickOnlyWarns() async throws {
        let test = SpeedTest(tool: try tool(#"echo '{"dl_throughput":1000000}'"#))
        let network = NetworkStatus()
        test.ask(network: network, usingPhoneData: true)
        XCTAssertTrue(test.isConfirmingPhoneData)
        XCTAssertFalse(test.isRunning)
        test.cancel()
        XCTAssertFalse(test.isConfirmingPhoneData)

        test.ask(network: network, usingPhoneData: true)
        test.ask(network: network, usingPhoneData: true)
        XCTAssertTrue(test.isRunning)
        try await eventually { !test.isRunning }
        // Con un resultado en pantalla también avisa antes de repetir.
        test.ask(network: network, usingPhoneData: true)
        XCTAssertTrue(test.isConfirmingPhoneData)
        XCTAssertFalse(test.isRunning)
    }

    func testMonitorMeasuresOnlyWhileRunning() async throws {
        let monitor = SystemMonitor()
        monitor.start()
        try await Task.sleep(for: .milliseconds(500))
        XCTAssertNotNil(monitor.memory)
        XCTAssertNotNil(monitor.disk)
        XCTAssertNil(monitor.cpu)
        try await Task.sleep(for: .milliseconds(2000))
        XCTAssertTrue((0...1).contains(try XCTUnwrap(monitor.cpu)))
        monitor.stop()
        let samples = monitor.cpuHistory.count
        try await Task.sleep(for: .milliseconds(2300))
        XCTAssertEqual(monitor.cpuHistory.count, samples)
    }

    func testCounterThatStartedOverCountsFromZero() {
        typealias Bytes = InterfaceCounters.Bytes
        XCTAssertEqual(Bytes(received: 100, sent: 50) - Bytes(received: 40, sent: 10), Bytes(received: 60, sent: 40))
        XCTAssertEqual(Bytes(received: 5, sent: 50) - Bytes(received: 40, sent: 10), Bytes(received: 0, sent: 40))
    }

    func testCPUUsageIsTheDifferenceBetweenTwoReadings() {
        typealias Ticks = SystemSensors.CPUTicks
        XCTAssertEqual(Ticks(busy: 150, total: 400).usage(since: Ticks(busy: 100, total: 200)), 0.25)
        XCTAssertNil(Ticks(busy: 100, total: 200).usage(since: Ticks(busy: 100, total: 200)))
    }

    func testSongPositionFollowsTheClockOnlyWhilePlaying() {
        let start = Date()
        var track = NowPlayingService.Track(player: .spotify, isPlaying: true, title: "a", artist: "b", album: "c",
                                            position: 10, duration: 60, positionDate: start)
        XCTAssertEqual(track.position(at: start + 5), 15)
        XCTAssertEqual(track.position(at: start + 500), 60)
        track.isPlaying = false
        XCTAssertEqual(track.position(at: start + 5), 10)
    }
}
