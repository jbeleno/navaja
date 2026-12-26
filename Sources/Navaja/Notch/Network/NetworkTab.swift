import SwiftUI

/// Pestaña «Red» del notch: la conexión de ahora y lo que lleva gastado a
/// la izquierda; la prueba de velocidad, solo si la pides, a la derecha.
struct NetworkTab: View {
    @ObservedObject var network: NetworkStatus
    @ObservedObject var speed: SpeedTest

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            connection.frame(width: 196, alignment: .leading)
            SectionDivider()
            test.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Conexión y gasto

    private var connection: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Image(systemName: network.kind.symbol)
                Text(network.kind.title)
                if network.isUsingPhoneData {
                    Text("gastando datos").font(NotchStyle.caption)
                } else if network.isLowDataMode {
                    Text("datos reducidos").font(NotchStyle.caption).foregroundStyle(NotchStyle.secondary)
                }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(network.isUsingPhoneData ? .orange : .white)
            Text(NetworkStatus.format(network.sessionBytes.total)).font(NotchStyle.figure).tracking(-0.6)
            Group {
                Text("en esta conexión, \(Text(network.sessionStart, style: .relative))")
                Text("↓ \(NetworkStatus.format(network.sessionBytes.received))  ↑ \(NetworkStatus.format(network.sessionBytes.sent))")
                Text("Ahora ↓ \(NetworkStatus.format(network.rate.received))/s  ↑ \(NetworkStatus.format(network.rate.sent))/s")
            }
            .font(NotchStyle.caption.monospacedDigit())
            .foregroundStyle(NotchStyle.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.9)
        }
    }

    // MARK: - Prueba de velocidad

    @ViewBuilder
    private var test: some View {
        switch speed.state {
        case _ where speed.isConfirmingPhoneData && network.isUsingPhoneData:
            phoneDataWarning
        case .idle:
            startPrompt(nil)
        case let .failed(message):
            startPrompt(message)
        case let .running(startedAt):
            VStack(alignment: .leading, spacing: 8) {
                Text("Midiendo…").font(.system(size: 13, weight: .semibold))
                TimelineView(.periodic(from: startedAt, by: 0.5)) { context in
                    let elapsed = context.date.timeIntervalSince(startedAt)
                    VStack(alignment: .leading, spacing: 4) {
                        LevelBar(value: elapsed / 20)
                        Text("\(Int(elapsed)) s de unos 20").font(NotchStyle.caption.monospacedDigit()).foregroundStyle(NotchStyle.secondary)
                    }
                }
                chip("Cancelar") { speed.cancel() }
            }
        case let .done(result):
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 18) {
                    metric("Bajada", value: mbps(result.downloadMbps), unit: "Mbps", big: true)
                    metric("Subida", value: mbps(result.uploadMbps), unit: "Mbps", big: true)
                }
                HStack(spacing: 18) {
                    if let label = result.responsivenessLabel {
                        metric("Respuesta", value: label, unit: "")
                            .help("Con la red ocupada (videollamadas, juegos). \(Int(result.responsivenessRPM ?? 0)) RPM")
                    }
                    if let latency = result.idleLatencyMs {
                        metric("Latencia", value: "\(Int(latency.rounded()))", unit: "ms")
                    }
                }
                HStack(spacing: 8) {
                    (Text("Hace \(Text(result.date, style: .relative))")
                        + Text(result.dataUsed.map { " · gastó \(NetworkStatus.format($0))" } ?? ""))
                        .font(NotchStyle.caption)
                        .foregroundStyle(NotchStyle.secondary)
                        .lineLimit(1)
                    Spacer()
                    measureButton(title: "Repetir")
                }
            }
        }
    }

    private func startPrompt(_ error: String?) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Velocidad").font(.system(size: 13, weight: .semibold))
            Text(error ?? "Solo mide cuando lo pulsas. Tarda unos 20 s, con los servidores de Apple.")
                .font(NotchStyle.caption)
                .foregroundStyle(error == nil ? AnyShapeStyle(NotchStyle.secondary) : AnyShapeStyle(NotchStyle.alert))
                .fixedSize(horizontal: false, vertical: true)
            measureButton(title: "Medir velocidad")
        }
    }

    private var phoneDataWarning: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Velocidad").font(.system(size: 13, weight: .semibold))
            Text("Estás con datos del iPhone: la prueba puede gastar cientos de MB.")
                .font(NotchStyle.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                measureButton(title: "Medir igualmente")
                chip("Cancelar") { speed.cancel() }
            }
        }
    }

    private func measureButton(title: String) -> some View {
        chip(title) { speed.ask(network: network, usingPhoneData: network.isUsingPhoneData) }
    }

    private func chip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(ChipStyle())
    }

    private func metric(_ label: String, value: String, unit: String, big: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(NotchStyle.caption).foregroundStyle(NotchStyle.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: big ? 26 : 13, weight: .semibold).monospacedDigit())
                if !unit.isEmpty { Text(unit).font(NotchStyle.caption).foregroundStyle(NotchStyle.secondary) }
            }
        }
    }

    private func mbps(_ value: Double) -> String {
        value >= 100 ? "\(Int(value.rounded()))" : String(format: "%.1f", value)
    }
}
