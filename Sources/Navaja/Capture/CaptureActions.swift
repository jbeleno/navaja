import AppKit

/// Capturar (área, ventana o pantalla) y OCR. Lo que se copia entra solo en el historial.
@MainActor
final class CaptureActions {
    private let editor = CaptureEditorController()
    private var isCapturing = false

    /// Abre la captura en el editor. No se copia ni se guarda nada hasta
    /// que lo pidas ahí (Copiar o Guardar); Borrar o Esc la descartan.
    func capture(_ mode: CaptureMode) {
        run(mode) { [editor] url in
            guard let data = try? Data(contentsOf: url), let image = NSImage(data: data) else {
                return ("No se pudo leer la captura", .warning)
            }
            editor.open(image)
            return nil
        }
    }

    func captureTextToClipboard() {
        run(.area) { url in
            let slowNotice = Task {
                try await Task.sleep(for: .seconds(1))
                Toast.show("Leyendo el texto… te aviso al acabar", kind: .working)
            }
            defer { slowNotice.cancel() }
            switch await TextRecognizer.copyText(reading: { (try? TextRecognizer.recognize(in: url)) ?? "" }) {
            case .copied: return ("Texto copiado", .copied)
            case .nothingFound: return ("No encontré texto", .warning)
            case .clipboardTaken: return ("Copiaste otra cosa mientras leía el texto: captúralo otra vez", .warning)
            case .replaced: return nil
            }
        }
    }

    /// `handle` devuelve el aviso a mostrar, o nil si no hace falta.
    private func run(_ mode: CaptureMode, _ handle: @escaping (URL) async -> (text: String, kind: Toast.Kind)?) {
        guard !isCapturing else { return }
        guard Permissions.ensureScreenCapture() else {
            Toast.show("Activa Navaja en Grabación de pantalla", kind: .warning)
            return
        }
        isCapturing = true
        editor.close()
        Task {
            let url = await ScreenCapture.capture(mode)
            // Leer el texto puede tardar: mientras, ya se puede capturar otra vez.
            isCapturing = false
            guard let url else { return }
            let message = await handle(url)
            try? FileManager.default.removeItem(at: url)
            if let message { Toast.show(message.text, kind: message.kind) }
        }
    }
}
