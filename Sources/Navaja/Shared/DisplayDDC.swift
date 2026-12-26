import Foundation
import IOKit

/// Habla con un monitor externo por DDC/CI (el canal de control que va por el
/// propio cable HDMI o DisplayPort), como hacen m1ddc y MonitorControl.
///
/// En Apple Silicon el canal es `IOAVService`, una API de IOKit sin cabecera
/// pública pero estable desde el M1. Solo escribe el brillo (VCP 0x10): hay
/// monitores que obedecen al escribir pero al leer devuelven el valor de antes,
/// así que Navaja recuerda el último que puso.
/// Sin estado propio; `ExternalBrightness` le habla siempre desde la misma cola.
final class DisplayDDC: @unchecked Sendable {
    private let service: AnyObject

    private init(service: AnyObject) {
        self.service = service
    }

    /// El primer monitor externo conectado, si hay alguno.
    static func external() -> DisplayDDC? {
        var iterator = io_iterator_t()
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("DCPAVServiceProxy"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }
        while case let entry = IOIteratorNext(iterator), entry != 0 {
            defer { IOObjectRelease(entry) }
            let location = IORegistryEntryCreateCFProperty(entry, "Location" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? String
            guard location == "External",
                  let service = IOAVServiceCreateWithService(kCFAllocatorDefault, entry)?.takeRetainedValue() else { continue }
            return DisplayDDC(service: service)
        }
        return nil
    }

    /// Brillo de 0 a 100. Se manda dos veces: algunos monitores se pierden la primera.
    func setBrightness(_ value: Int) {
        let clamped = UInt16(max(0, min(100, value)))
        var packet: [UInt8] = [0x84, 0x03, 0x10, UInt8(clamped >> 8), UInt8(clamped & 0xFF), 0]
        packet[5] = packet[0..<5].reduce(0x6E ^ 0x51) { $0 ^ $1 }
        for _ in 0..<2 {
            _ = packet.withUnsafeMutableBytes { IOAVServiceWriteI2C(service, 0x37, 0x51, $0.baseAddress, 6) }
            usleep(10_000)
        }
    }

    /// Lo que dice el monitor (al arrancar sirve; luego puede ir con retraso).
    func brightness() -> Int? {
        var request: [UInt8] = [0x82, 0x01, 0x10, 0]
        request[3] = request[0..<3].reduce(0x6E ^ 0x51) { $0 ^ $1 }
        var reply = [UInt8](repeating: 0, count: 12)
        let wrote = request.withUnsafeMutableBytes { IOAVServiceWriteI2C(service, 0x37, 0x51, $0.baseAddress, 4) }
        guard wrote == KERN_SUCCESS else { return nil }
        usleep(40_000)
        let read = reply.withUnsafeMutableBytes { IOAVServiceReadI2C(service, 0x37, 0x51, $0.baseAddress, 12) }
        guard read == KERN_SUCCESS, reply[2] == 0x02, reply[3] == 0x00 else { return nil }
        return Int(reply[8]) << 8 | Int(reply[9])
    }
}

@_silgen_name("IOAVServiceCreateWithService")
private func IOAVServiceCreateWithService(_ allocator: CFAllocator?, _ service: io_service_t) -> Unmanaged<AnyObject>?
@_silgen_name("IOAVServiceWriteI2C")
private func IOAVServiceWriteI2C(_ service: AnyObject, _ chip: UInt32, _ offset: UInt32, _ buffer: UnsafeMutableRawPointer?, _ size: UInt32) -> IOReturn
@_silgen_name("IOAVServiceReadI2C")
private func IOAVServiceReadI2C(_ service: AnyObject, _ chip: UInt32, _ offset: UInt32, _ buffer: UnsafeMutableRawPointer?, _ size: UInt32) -> IOReturn
