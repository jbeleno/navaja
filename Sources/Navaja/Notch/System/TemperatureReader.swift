import Foundation

/// Temperaturas de los sensores del chip, la batería y el SSD.
///
/// macOS no tiene API pública para esto en Apple Silicon. Se usan las
/// mismas funciones de IOKit que Stats (sacadas con `nm -u` sobre su
/// Sensors.framework): están exportadas pero sin cabecera, y no piden
/// permisos. Si un macOS futuro las quita, la pestaña enseña «—».
final class TemperatureReader {
    struct Reading {
        /// Media de los sensores del chip (tdie).
        var chip: Double?
        var battery: Double?
        var ssd: Double?
    }

    private let client: AnyObject
    private let sensors: [(name: String, service: AnyObject)]

    init() {
        client = IOHIDEventSystemClientCreate(kCFAllocatorDefault).takeRetainedValue()
        // Página 0xff00, uso 5: los sensores de temperatura de Apple.
        _ = IOHIDEventSystemClientSetMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let services = IOHIDEventSystemClientCopyServices(client)?.takeRetainedValue() as? [AnyObject] ?? []
        sensors = services.compactMap { service in
            guard let name = IOHIDServiceClientCopyProperty(service, "Product" as CFString)?.takeRetainedValue() as? String else { return nil }
            return (name, service)
        }
    }

    func read() -> Reading {
        var chip: [Double] = []
        var battery: [Double] = []
        var ssd: [Double] = []
        for sensor in sensors {
            guard let event = IOHIDServiceClientCopyEvent(sensor.service, Self.temperatureEvent, 0, 0)?.takeRetainedValue() else { continue }
            let celsius = IOHIDEventGetFloatValue(event, Int32(Self.temperatureEvent << 16))
            // Algún sensor da valores imposibles (-9201 °C): fuera.
            guard (1..<130).contains(celsius) else { continue }
            if sensor.name.hasPrefix("PMU"), sensor.name.contains("tdie") {
                chip.append(celsius)
            } else if sensor.name.hasPrefix("gas gauge battery") {
                battery.append(celsius)
            } else if sensor.name.hasPrefix("NAND") {
                ssd.append(celsius)
            }
        }
        return Reading(chip: Self.average(chip), battery: Self.average(battery), ssd: ssd.max())
    }

    private static let temperatureEvent: Int64 = 15

    private static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

@_silgen_name("IOHIDEventSystemClientCreate")
private func IOHIDEventSystemClientCreate(_ allocator: CFAllocator?) -> Unmanaged<AnyObject>
@_silgen_name("IOHIDEventSystemClientSetMatching")
private func IOHIDEventSystemClientSetMatching(_ client: AnyObject, _ matching: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices")
private func IOHIDEventSystemClientCopyServices(_ client: AnyObject) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty")
private func IOHIDServiceClientCopyProperty(_ service: AnyObject, _ key: CFString) -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDServiceClientCopyEvent")
private func IOHIDServiceClientCopyEvent(_ service: AnyObject, _ type: Int64, _ options: Int32, _ timestamp: Int64) -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDEventGetFloatValue")
private func IOHIDEventGetFloatValue(_ event: AnyObject, _ field: Int32) -> Double
