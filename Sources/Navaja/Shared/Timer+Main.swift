import Foundation

extension Timer {
    /// En el hilo principal y también con un menú abierto o arrastrando.
    /// Con holgura, para que macOS junte despertares.
    @MainActor
    static func onMain(every interval: TimeInterval, _ body: @escaping @MainActor () -> Void) -> Timer {
        scheduleOnMain(Timer(timeInterval: interval, repeats: true) { _ in MainActor.assumeIsolated { body() } }, tolerance: interval * 0.1)
    }

    @MainActor
    static func onMain(after delay: TimeInterval, tolerance: TimeInterval, _ body: @escaping @MainActor () -> Void) -> Timer {
        scheduleOnMain(Timer(timeInterval: delay, repeats: false) { _ in MainActor.assumeIsolated { body() } }, tolerance: tolerance)
    }

    private static func scheduleOnMain(_ timer: Timer, tolerance: TimeInterval) -> Timer {
        timer.tolerance = tolerance
        RunLoop.main.add(timer, forMode: .common)
        return timer
    }
}
