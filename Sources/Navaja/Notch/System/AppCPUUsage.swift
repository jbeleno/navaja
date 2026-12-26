import Darwin
import Foundation

/// Qué apps gastan más CPU ahora. Suma los procesos de cada app (Dia y
/// todos sus «Dia Helper» cuentan como Dia) usando la ruta del ejecutable:
/// el primer `.app` de la ruta es la app. Los procesos de otros usuarios
/// (root, WindowServer) no se dejan leer sin root y no salen.
final class AppCPUUsage {
    struct Entry: Identifiable, Equatable {
        let name: String
        /// Como el Monitor de Actividad: 100 % es un núcleo entero.
        let percent: Double
        var id: String { name }
    }

    private var previous: (times: [pid_t: UInt64], at: UInt64)?
    private var names: [pid_t: String] = [:]

    func reset() {
        previous = nil
    }

    /// La primera llamada solo toma la referencia y devuelve vacío.
    func top(_ count: Int) -> [Entry] {
        let now = mach_absolute_time()
        let times = cpuTimes()
        defer { previous = (times, now) }
        guard let previous, now > previous.at else { return [] }
        let elapsed = Double(now - previous.at)
        var byApp: [String: UInt64] = [:]
        for (pid, time) in times {
            guard let before = previous.times[pid], time > before, let name = name(of: pid) else { continue }
            byApp[name, default: 0] += time - before
        }
        names = names.filter { times[$0.key] != nil }
        return byApp
            .map { Entry(name: $0.key, percent: Double($0.value) / elapsed * 100) }
            .filter { $0.percent >= 1 }
            .sorted { $0.percent > $1.percent }
            .prefix(count)
            .map { $0 }
    }

    /// Tiempo de CPU de cada proceso, en las mismas unidades que
    /// `mach_absolute_time` (en Apple Silicon el kernel no da nanosegundos).
    private func cpuTimes() -> [pid_t: UInt64] {
        let capacity = Int(proc_listallpids(nil, 0)) + 64
        var pids = [pid_t](repeating: 0, count: capacity)
        let found = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<pid_t>.stride)))
        var times: [pid_t: UInt64] = [:]
        var info = proc_taskinfo()
        let size = Int32(MemoryLayout<proc_taskinfo>.stride)
        for pid in pids.prefix(max(found, 0)) where pid > 0 {
            guard proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, size) == size else { continue }
            times[pid] = info.pti_total_user + info.pti_total_system
        }
        return times
    }

    private func name(of pid: pid_t) -> String? {
        if let name = names[pid] { return name }
        var buffer = [UInt8](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        let path = String(decoding: buffer.prefix(Int(length)), as: UTF8.self)
        let parts = path.split(separator: "/")
        let name = parts.first { $0.hasSuffix(".app") }.map { String($0.dropLast(4)) }
            ?? Self.toolName(parts) ?? "?"
        names[pid] = name
        return name
    }

    /// Fuera de una app, el nombre del ejecutable. Algunas herramientas
    /// guardan cada versión con su número (`claude/versions/2.1.308`): ahí
    /// vale la carpeta de encima de `versions`.
    private static func toolName(_ parts: [Substring]) -> String? {
        guard let last = parts.last else { return nil }
        guard last.first?.isNumber == true else { return String(last) }
        return parts.dropLast().last { $0 != "versions" }.map(String.init)
    }
}
