import AppKit
import XCTest
@testable import Navaja

/// Nunca activa el modo «tapa cerrada»: cambia un ajuste del núcleo, común a todo el Mac.
@MainActor
final class KeepAwakeTests: XCTestCase {
    private var reading = PowerReading(isPluggedIn: false, percent: 80, minutesLeft: 200)

    private func makePower() -> PowerStatus {
        PowerStatus { [weak self] in self?.reading }
    }

    func testStopsWhenTheBatteryRunsLowAndDoesNotStartAgain() async throws {
        let power = makePower()
        let keepAwake = KeepAwake(power: power)
        defer { keepAwake.stop() }
        keepAwake.start(.untilOff)
        reading.percent = 16
        power.refresh()
        try await Task.sleep(for: .milliseconds(50))
        XCTAssertTrue(keepAwake.isActive)
        reading.percent = 15
        power.refresh()
        try await eventually { !keepAwake.isActive }
        keepAwake.start(.hour1)
        XCTAssertFalse(keepAwake.isActive)
        reading.isPluggedIn = true
        power.refresh()
        keepAwake.start(.hour1)
        XCTAssertTrue(keepAwake.isActive)
    }

    func testWhilePluggedInEndsWhenUnplugged() async throws {
        let power = makePower()
        let keepAwake = KeepAwake(power: power)
        defer { keepAwake.stop() }
        keepAwake.start(.whilePluggedIn)
        XCTAssertFalse(keepAwake.isActive)
        reading.isPluggedIn = true
        power.refresh()
        keepAwake.start(.whilePluggedIn)
        XCTAssertTrue(keepAwake.isActive)
        reading.isPluggedIn = false
        power.refresh()
        try await eventually { !keepAwake.isActive }
    }

    func testPowerSummary() {
        let power = makePower()
        XCTAssertEqual(power.summary, "Con batería · 80 % · unas 3 h 20 min")
        reading.minutesLeft = nil
        power.refresh()
        XCTAssertEqual(power.summary, "Con batería · 80 % · calculando cuánto queda…")
        reading = PowerReading(isPluggedIn: true, isCharging: true, percent: 81)
        power.refresh()
        XCTAssertEqual(power.summary, "Enchufado · 81 % cargando")
        reading = PowerReading()
        power.refresh()
        XCTAssertEqual(power.summary, "Enchufado")
    }

    func testStopsOnWakeIfTheTimeRanOutWhileAsleep() {
        var now = Date()
        let keepAwake = KeepAwake(power: makePower(), now: { now })
        defer { keepAwake.stop() }
        keepAwake.start(.hour1)
        XCTAssertEqual(keepAwake.remainingText, "quedan 1 h 0 min")

        now += 20 * 60
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        XCTAssertTrue(keepAwake.isActive)
        XCTAssertEqual(keepAwake.remainingText, "quedan 40 min")

        now += 3 * 60 * 60
        NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.didWakeNotification, object: nil)
        XCTAssertFalse(keepAwake.isActive)
        XCTAssertNil(keepAwake.endsAt)
    }

    func testBatteryLimits() {
        XCTAssertNil(AwakeLimits.stopReason(whilePluggedIn: false, isPluggedIn: false, percent: 16))
        XCTAssertEqual(AwakeLimits.stopReason(whilePluggedIn: false, isPluggedIn: false, percent: 15), .lowBattery(15))
        XCTAssertNil(AwakeLimits.stopReason(whilePluggedIn: false, isPluggedIn: true, percent: 3))
        XCTAssertEqual(AwakeLimits.stopReason(whilePluggedIn: true, isPluggedIn: false, percent: 90), .unplugged)
        XCTAssertNil(AwakeLimits.stopReason(whilePluggedIn: true, isPluggedIn: true, percent: 90))
        XCTAssertNil(AwakeLimits.stopReason(whilePluggedIn: false, isPluggedIn: false, percent: nil))
    }

    func testClosedLidLetsGoSooner() {
        func reason(closed: Bool, heat: ProcessInfo.ThermalState = .nominal, pluggedIn: Bool = false, percent: Int? = 80) -> AwakeLimits.LidStopReason? {
            AwakeLimits.lidStopReason(isClosed: closed, heat: heat, isPluggedIn: pluggedIn, percent: percent)
        }
        XCTAssertNil(reason(closed: true))
        XCTAssertEqual(reason(closed: true, heat: .serious), .heat)
        XCTAssertEqual(reason(closed: true, heat: .critical, pluggedIn: true), .heat)
        XCTAssertNil(reason(closed: true, heat: .fair))
        XCTAssertNil(reason(closed: false, heat: .critical))
        XCTAssertEqual(reason(closed: false, percent: 20), .lowBattery(20))
        XCTAssertNil(reason(closed: true, percent: 21))
        XCTAssertNil(reason(closed: true, pluggedIn: true, percent: 5))
    }
}
