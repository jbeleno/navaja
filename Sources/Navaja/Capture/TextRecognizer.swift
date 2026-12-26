import AppKit
import Vision

/// OCR con Vision, el mismo `VNRecognizeTextRequest` que usa Shottr.
enum TextRecognizer {
    static func recognize(in url: URL) throws -> String {
        try recognize(with: VNImageRequestHandler(url: url))
    }

    static func recognize(in image: CGImage) throws -> String {
        try recognize(with: VNImageRequestHandler(cgImage: image))
    }

    /// Una imagen ya leída del disco o del portapapeles.
    static func recognize(in data: Data) throws -> String {
        try recognize(with: VNImageRequestHandler(data: data))
    }

    enum CopyResult {
        case copied, nothingFound
        /// Se copió otra cosa mientras leía, y no se pisa.
        case clipboardTaken
        /// Después se pidió leer otra: vale la última.
        case replaced
    }

    @MainActor private static var lastReading = 0

    /// Lee y copia lo leído. La primera vez desde que se abre Navaja puede tardar cerca de un minuto.
    @MainActor
    static func copyText(to pasteboard: NSPasteboard = .general, reading read: @escaping @Sendable () -> String) async -> CopyResult {
        lastReading += 1
        let reading = lastReading
        let before = pasteboard.changeCount
        let text = await Task.detached(priority: .userInitiated, operation: read).value
        guard reading == lastReading else { return .replaced }
        guard !text.isEmpty else { return .nothingFound }
        guard pasteboard.changeCount == before else { return .clipboardTaken }
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        return .copied
    }

    private static func recognize(with handler: VNImageRequestHandler) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.recognitionLanguages = ["es-ES", "en-US"]
        try handler.perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }
}
