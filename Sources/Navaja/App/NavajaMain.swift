import AppKit

@main
struct NavajaMain {
    @MainActor
    static func main() {
        if CommandLine.arguments.contains(LidGuard.argument) { return LidGuard.run() }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}
