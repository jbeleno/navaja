import Darwin
import Foundation

/// Lecturas del sistema con las llamadas del kernel que usa el Monitor de
/// Actividad (y Stats). Ninguna necesita permisos ni root.
enum SystemSensors {
    /// Contadores de CPU de todos los núcleos, sumados. El uso es la
    /// diferencia entre dos lecturas.
    struct CPUTicks {
        let busy: UInt64
        let total: UInt64

        func usage(since previous: CPUTicks) -> Double? {
            let total = total &- previous.total
            guard total > 0 else { return nil }
            return Double(busy &- previous.busy) / Double(total)
        }
    }

    static func cpuTicks() -> CPUTicks? {
        var cpus: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &cpus, &info, &infoCount) == KERN_SUCCESS,
              let info else { return nil }
        defer {
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }
        var busy: UInt64 = 0
        var total: UInt64 = 0
        for cpu in 0..<Int(cpus) {
            let base = cpu * Int(CPU_STATE_MAX)
            func ticks(_ state: Int32) -> UInt64 { UInt64(UInt32(bitPattern: info[base + Int(state)])) }
            let used = ticks(CPU_STATE_USER) + ticks(CPU_STATE_SYSTEM) + ticks(CPU_STATE_NICE)
            busy += used
            total += used + ticks(CPU_STATE_IDLE)
        }
        return CPUTicks(busy: busy, total: total)
    }

    struct Memory {
        enum Pressure { case normal, warning, critical }

        /// Lo que el Monitor de Actividad llama «Memoria usada»: la de las
        /// apps, la fija del sistema y la comprimida.
        let used: UInt64
        let total: UInt64
        let swapUsed: UInt64
        let pressure: Pressure
    }

    static func memory() -> Memory? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let page = UInt64(getpagesize())
        let app = UInt64(stats.internal_page_count) - min(UInt64(stats.purgeable_count), UInt64(stats.internal_page_count))
        let used = (app + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page

        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        let swapUsed = sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0 ? swap.xsu_used : 0

        let pressure: Memory.Pressure
        switch sysctlInt32("kern.memorystatus_vm_pressure_level") {
        case 4: pressure = .critical
        case 2: pressure = .warning
        default: pressure = .normal
        }
        return Memory(used: used, total: ProcessInfo.processInfo.physicalMemory, swapUsed: swapUsed, pressure: pressure)
    }

    struct Disk {
        let free: Int64
        let total: Int64
    }

    /// El disco de arranque. «Libre» cuenta lo que macOS puede liberar
    /// (cachés, copias de iCloud), como en Ajustes.
    static func disk() -> Disk? {
        let keys: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
        guard let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
              let free = values.volumeAvailableCapacityForImportantUsage,
              let total = values.volumeTotalCapacity else { return nil }
        return Disk(free: free, total: Int64(total))
    }

    static var bootDate: Date? {
        var boot = timeval()
        var size = MemoryLayout<timeval>.size
        guard sysctlbyname("kern.boottime", &boot, &size, nil, 0) == 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(boot.tv_sec))
    }

    private static func sysctlInt32(_ name: String) -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        return sysctlbyname(name, &value, &size, nil, 0) == 0 ? value : nil
    }
}
