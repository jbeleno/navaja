import AppKit
import Carbon.HIToolbox
import SwiftUI
import XCTest
@testable import Navaja

@MainActor
final class CaptureEditorTests: XCTestCase {
    /// Como una captura Retina: 400×200 píxeles que se ven a 200×100. Roja, con el cuarto de arriba a la izquierda azul.
    private func makeCapture() throws -> NSImage {
        let context = try XCTUnwrap(CGContext(data: nil, width: 400, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 200))
        context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 100, width: 200, height: 100))
        return NSImage(cgImage: try XCTUnwrap(context.makeImage()), size: NSSize(width: 200, height: 100))
    }

    func testCropsWhatIsSelectedAndCanGoBack() throws {
        let model = CaptureEditorModel(image: try makeCapture())
        model.selection = CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        XCTAssertEqual(model.selectionPixelSize, CGSize(width: 200, height: 100))
        model.applyCrop()
        XCTAssertEqual(model.pixelSize, CGSize(width: 200, height: 100))
        XCTAssertEqual(model.image.size, NSSize(width: 100, height: 50))
        XCTAssertEqual(model.sampler?.color(at: CGPoint(x: 0.5, y: 0.5))?.hex, "#0000FF")
        model.reset()
        XCTAssertFalse(model.isModified)
        XCTAssertEqual(model.sampler?.color(at: CGPoint(x: 0.9, y: 0.9))?.hex, "#FF0000")
    }

    /// Sin esto se pega al doble de tamaño que una captura hecha con macOS.
    func testThePNGKeepsItsRetinaSize() throws {
        let model = CaptureEditorModel(image: try makeCapture())
        let png = try XCTUnwrap(NSImage(data: try XCTUnwrap(model.pngData)))
        XCTAssertEqual(png.size, NSSize(width: 200, height: 100))
        XCTAssertEqual(png.representations.first?.pixelsWide, 400)
    }

    func testCopiesTheTextUnlessSomethingElseWasCopiedMeanwhile() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let model = CaptureEditorModel(image: try makeCapture()) { _ in Thread.sleep(forTimeInterval: 0.1); return "leído" }
        var status = await model.copyText(to: pasteboard)
        XCTAssertEqual(status, "Texto copiado")
        XCTAssertEqual(pasteboard.string(forType: .string), "leído")
        let reading = Task { await model.copyText(to: pasteboard) }
        try await Task.sleep(for: .milliseconds(30))
        pasteboard.clearContents()
        pasteboard.setString("otra cosa", forType: .string)
        status = await reading.value
        XCTAssertEqual(status, "Copiaste otra cosa mientras leía · ⌘T otra vez")
        XCTAssertEqual(pasteboard.string(forType: .string), "otra cosa")
    }

    /// Con dos lecturas a la vez vale la última, acabe cuando acabe la primera.
    func testTheLastReadingWins() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        for (first, second) in [(0.05, 0.15), (0.15, 0.05)] {
            pasteboard.clearContents()
            let old = Task { await TextRecognizer.copyText(to: pasteboard) { Thread.sleep(forTimeInterval: first); return "primera" } }
            try await Task.sleep(for: .milliseconds(10))
            let new = await TextRecognizer.copyText(to: pasteboard) { Thread.sleep(forTimeInterval: second); return "última" }
            let replaced = await old.value
            XCTAssertEqual(new, .copied)
            XCTAssertEqual(replaced, .replaced)
            XCTAssertEqual(pasteboard.string(forType: .string), "última")
        }
    }

    /// Junto al borde, el píxel del centro de la lupa sigue siendo el que se copia.
    func testTheLoupeIsCenteredAtTheEdgesToo() throws {
        let sampler = try XCTUnwrap(CaptureEditorModel(image: try makeCapture()).sampler)
        for point in [CGPoint(x: 0, y: 0), CGPoint(x: 0.999, y: 0.999), CGPoint(x: 0.5, y: 0), CGPoint(x: 0.3, y: 0.3)] {
            let patch = try XCTUnwrap(sampler.patch(at: point, radius: 5))
            XCTAssertEqual(patch.width, 11)
            XCTAssertEqual(patch.height, 11)
            XCTAssertEqual(PixelSampler(image: patch).color(at: CGPoint(x: 0.5, y: 0.5)), sampler.color(at: point))
        }
    }

    func testDeleteDiscardsTheCapture() async throws {
        var closed = 0
        let window = NSPanel(contentRect: NSRect(x: 40_000, y: 40_000, width: 760, height: 400), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: CropEditorView(model: CaptureEditorModel(image: try makeCapture())) { closed += 1 })
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        try await Task.sleep(for: .milliseconds(200))
        let key = try XCTUnwrap(CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_Delete), keyDown: true))
        _ = window.performKeyEquivalent(with: try XCTUnwrap(NSEvent(cgEvent: key)))
        try await eventually { closed == 1 }
    }
}
