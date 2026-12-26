import XCTest

extension XCTestCase {
    /// Espera a que se cumpla, hasta 5 s: con el Mac cargado, un tiempo fijo falla a veces.
    @MainActor
    func eventually(_ what: String = "", file: StaticString = #filePath, line: UInt = #line, _ condition: () -> Bool) async throws {
        for _ in 0..<250 {
            if condition() { return }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTFail("No llegó a pasar\(what.isEmpty ? "" : ": \(what)")", file: file, line: line)
    }
}
