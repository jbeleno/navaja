import SwiftUI

/// Pestaña «Mac»: CPU, memoria y temperatura arriba; lo que más gasta, el
/// disco y cuánto lleva encendido abajo.
struct SystemTab: View {
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                cpu
                SectionDivider()
                memory.fixedSize(horizontal: true, vertical: false)
                SectionDivider()
                temperature.fixedSize(horizontal: true, vertical: false)
            }
            .frame(height: 84)
            Spacer(minLength: 8)
            footer
        }
    }

    // MARK: - Medidas

    private var cpu: some View {
        VStack(alignment: .leading, spacing: 1) {
            measure("CPU", monitor.cpu.map { "\(Int(($0 * 100).rounded())) %" } ?? "—", tint: (monitor.cpu ?? 0) > 0.85 ? .orange : .white)
            Spacer(minLength: 0)
            Sparkline(values: monitor.cpuHistory, capacity: SystemMonitor.historyLength)
                .stroke(.white, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                .background(alignment: .bottom) { Rectangle().fill(NotchStyle.track).frame(height: 1) }
                .frame(height: 28)
                .help("Últimos 2 minutos")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var memory: some View {
        VStack(alignment: .leading, spacing: 1) {
            measure("Memoria", monitor.memory.map { Self.memoryText($0.used) } ?? "—", tint: pressureTint)
            note(monitor.memory.map { "de \(Self.memoryText($0.total))" } ?? " ")
            note(memoryDetail)
        }
    }

    private var temperature: some View {
        let reading = monitor.temperature
        return VStack(alignment: .leading, spacing: 1) {
            measure("Chip", reading.chip.map { "\(Int($0.rounded())) °C" } ?? "—", tint: thermalTint)
            note(thermalText)
            note([reading.battery.map { "Batería \(Int($0.rounded()))°" }, reading.ssd.map { "SSD \(Int($0.rounded()))°" }]
                .compactMap { $0 }.joined(separator: " · "))
        }
        .help("Media de los sensores del chip. Por encima de 100 °C macOS lo frena para enfriarlo")
    }

    private func measure(_ title: String, _ value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            note(title)
            Text(value).font(NotchStyle.figure).tracking(-0.6).foregroundStyle(tint).lineLimit(1)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(NotchStyle.caption.monospacedDigit()).foregroundStyle(NotchStyle.secondary).lineLimit(1)
    }

    // MARK: - Pie

    private var footer: some View {
        HStack(alignment: .bottom, spacing: 12) {
            HStack(spacing: 6) {
                if monitor.topApps.isEmpty { note(monitor.cpu == nil ? "Midiendo…" : "Nada destaca") }
                ForEach(monitor.topApps) { app in
                    HStack(spacing: 4) {
                        Text(Self.short(app.name))
                        Text("\(Int(app.percent.rounded())) %").monospacedDigit().foregroundStyle(NotchStyle.secondary)
                    }
                    .font(NotchStyle.caption)
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .frame(height: 24)
                    .background(NotchStyle.fill, in: Capsule())
                }
            }
            .help("Lo que más CPU gasta")
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 1) {
                if let disk = monitor.disk { note("\(disk.free / 1_000_000_000) GB libres").help("Disco de \(disk.total / 1_000_000_000) GB") }
                if let boot = monitor.bootDate { note("Encendido \(Self.uptimeText(since: boot))") }
            }
        }
    }

    // MARK: - Textos y colores

    private var pressureTint: Color {
        switch monitor.memory?.pressure {
        case .critical: NotchStyle.alert
        case .warning: .orange
        default: .white
        }
    }

    private var memoryDetail: String {
        guard let memory = monitor.memory else { return " " }
        let pressure = switch memory.pressure {
        case .normal: "Presión normal"
        case .warning: "Presión alta"
        case .critical: "Presión crítica"
        }
        return memory.swapUsed > 0 ? "\(pressure), swap \(Self.memoryText(memory.swapUsed))" : pressure
    }

    private var thermalTint: Color {
        switch monitor.thermalState {
        case .critical: NotchStyle.alert
        case .serious: .orange
        default: (monitor.temperature.chip ?? 0) >= 95 ? .orange : .white
        }
    }

    /// El estado térmico es lo que macOS hace con la temperatura: a partir
    /// de «serio» baja la velocidad del chip.
    private var thermalText: String {
        switch monitor.thermalState {
        case .nominal: "Normal"
        case .fair: "Templado"
        case .serious: "Caliente · va más lento"
        case .critical: "Muy caliente · frenado"
        @unknown default: " "
        }
    }

    /// En GB binarios, como el Monitor de Actividad (16 GB de RAM son 16,0).
    private static func memoryText(_ bytes: UInt64) -> String {
        let gigabytes = Double(bytes) / 1_073_741_824
        let digits = gigabytes.rounded() == gigabytes ? 0 : 1
        return gigabytes.formatted(.number.precision(.fractionLength(digits))) + " GB"
    }

    /// Nombres cortos para que quepan las tres cápsulas.
    private static func short(_ name: String) -> String {
        // «com.apple.Virtualization.VirtualMachine»: lo que dice algo es el final.
        let name = name.hasPrefix("com.") ? name.split(separator: ".").last.map(String.init) ?? name : name
        return name.count > 12 ? name.prefix(11) + "…" : name
    }

    private static func uptimeText(since boot: Date) -> String {
        let hours = Int(Date().timeIntervalSince(boot) / 3600)
        if hours < 1 { return "menos de 1 h" }
        return hours >= 24 ? "\(hours / 24) d \(hours % 24) h" : "\(hours) h"
    }
}

/// Línea de la CPU: el valor más nuevo a la derecha; mientras se llena,
/// empieza por la izquierda en vez de estirarse.
private struct Sparkline: Shape {
    let values: [Double]
    let capacity: Int

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard values.count > 1 else { return path }
        let step = rect.width / CGFloat(max(capacity - 1, 1))
        for (index, value) in values.enumerated() {
            let point = CGPoint(x: CGFloat(index) * step,
                                y: rect.maxY - CGFloat(min(max(value, 0), 1)) * rect.height)
            index == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        return path
    }
}
