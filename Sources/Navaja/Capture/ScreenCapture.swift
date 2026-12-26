import AppKit

enum CaptureMode {
    /// Arrastras un rectángulo. Con espacio cambias a «ventana».
    case area
    /// Haces clic en una ventana.
    case window
    /// La pantalla donde está el ratón, sin seleccionar nada.
    case screen
}

/// Capturas con la herramienta del sistema (`screencapture`).
/// Shottr pide en sus entitlements el servicio
/// `com.apple.screencapture.interactive`, que es esta misma selección.
enum ScreenCapture {
    /// Devuelve el PNG capturado, o nil si se pulsó Esc.
    @MainActor
    static func capture(_ mode: CaptureMode) async -> URL? {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("navaja-\(UUID().uuidString).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        // -o: sin sombra al capturar ventanas
        process.arguments = arguments(for: mode) + [url.path]

        return await withCheckedContinuation { continuation in
            process.terminationHandler = { _ in
                let captured = FileManager.default.fileExists(atPath: url.path)
                continuation.resume(returning: captured ? url : nil)
            }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(returning: nil)
            }
        }
    }

    @MainActor
    private static func arguments(for mode: CaptureMode) -> [String] {
        switch mode {
        case .area: ["-i", "-o"]
        case .window: ["-i", "-W", "-o"]
        case .screen: ["-R", screenUnderMouseRect()]
        }
    }

    /// La pantalla en la que estás (la del ratón), como rectángulo para
    /// `screencapture -R x,y,ancho,alto`. Se usa -R y no -D porque la
    /// numeración de -D no coincide siempre con el orden de `NSScreen.screens`.
    /// macOS mide desde abajo a la izquierda; screencapture desde arriba a la
    /// izquierda de la pantalla principal, por eso se invierte la y.
    @MainActor
    private static func screenUnderMouseRect() -> String {
        guard let primary = NSScreen.screens.first else { return "0,0,1,1" }
        let frame = (NSScreen.underMouse ?? primary).frame
        let top = primary.frame.maxY - frame.maxY
        return "\(Int(frame.minX)),\(Int(top)),\(Int(frame.width)),\(Int(frame.height))"
    }
}
