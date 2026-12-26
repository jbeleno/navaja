import SwiftUI

/// Pestaña «Energía» del notch: la batería a la izquierda y «mantener
/// despierto» a la derecha, con una duración por botón.
struct EnergyTab: View {
    @ObservedObject var keepAwake: KeepAwake
    @ObservedObject var power: PowerStatus
    @State var isConfirmingLid = false

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            battery.frame(width: 140, alignment: .leading)
            SectionDivider()
            if isConfirmingLid { lidBanner } else { awake }
        }
    }

    // MARK: - Batería

    private var battery: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 7) {
                Text(power.percent.map { "\($0) %" } ?? "—").font(NotchStyle.figure).tracking(-0.6)
                Image(systemName: power.symbol).font(.system(size: 16))
            }
            .foregroundStyle(lowBattery ? NotchStyle.alert : .white)
            if let percent = power.percent { LevelBar(value: Double(percent) / 100, color: barColor) }
            VStack(alignment: .leading, spacing: 1) {
                Text(statusLine)
                if let minutes = power.minutesLeft { Text("Quedan unas \(format(minutes))") }
            }
            .font(NotchStyle.caption)
            .foregroundStyle(NotchStyle.secondary)
            Spacer(minLength: 2)
            Button("Apagar pantalla") { keepAwake.turnOffScreen() }
                .buttonStyle(ChipStyle())
                .help("Pantalla y luz del teclado apagadas; el Mac sigue despierto. Se vuelve con el ratón o una tecla")
        }
    }

    private var statusLine: String {
        if power.isPluggedIn { return power.isCharging ? "Enchufado · cargando" : "Enchufado" }
        return power.minutesLeft == nil ? "Con batería · calculando…" : "Con batería"
    }

    private var lowBattery: Bool {
        !power.isPluggedIn && (power.percent ?? 100) <= AwakeLimits.lowBatteryPercent
    }

    private var barColor: Color {
        if power.isPluggedIn { return .green }
        return lowBattery ? NotchStyle.alert : .white
    }

    // MARK: - Mantener despierto

    private var awake: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("Mantener despierto").font(.system(size: 13, weight: .semibold))
                Spacer()
                if keepAwake.isActive { Button("Apagar") { keepAwake.stop() }.buttonStyle(ChipStyle()) }
            }
            .frame(height: 26)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                ForEach(KeepAwake.Duration.allCases, id: \.self) { chip($0) }
                if LidSleep.isClosed != nil { lidChip }
            }
            Spacer(minLength: 0)
            Text(footnote)
                .font(NotchStyle.caption)
                .foregroundStyle(NotchStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footnote: String {
        if let report = keepAwake.lidReport { return report }
        return keepAwake.isLidMode
            ? "Aguanta con la tapa cerrada hasta el \(AwakeLimits.lidBatteryPercent) % de batería."
            : "Con batería se apaga solo al \(AwakeLimits.lowBatteryPercent) %."
    }

    private var lidChip: some View {
        Button("Tapa cerrada") {
            if keepAwake.isLidMode { keepAwake.endLidMode() } else { isConfirmingLid = true }
        }
        .buttonStyle(ChipStyle(isSelected: keepAwake.isLidMode, fillsWidth: true))
        .accessibilityAddTraits(keepAwake.isLidMode ? .isSelected : [])
        .help("Que siga despierto aunque cierres el MacBook")
    }

    private var lidBanner: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(LidWarning.title, systemImage: "exclamationmark.triangle.fill")
                .labelStyle(LidWarningLabel())
                .font(.system(size: 13, weight: .semibold))
            Text(LidWarning.text)
                .font(NotchStyle.caption)
                .foregroundStyle(NotchStyle.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Button(LidWarning.confirm) {
                    isConfirmingLid = false
                    keepAwake.startLidMode()
                }
                .buttonStyle(ChipStyle(isSelected: true))
                Button("Cancelar") { isConfirmingLid = false }.buttonStyle(ChipStyle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func chip(_ duration: KeepAwake.Duration) -> some View {
        let selected = keepAwake.mode == duration
        let unavailable = duration == .whilePluggedIn && !power.isPluggedIn
        return Button(shortTitle(duration)) {
            selected ? keepAwake.stop() : keepAwake.start(duration)
        }
        .buttonStyle(ChipStyle(isSelected: selected, fillsWidth: true))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .opacity(unavailable ? 0.4 : 1)
        .help(unavailable ? "Solo cuando estás enchufado" : duration.title)
    }

    private func shortTitle(_ duration: KeepAwake.Duration) -> String {
        switch duration {
        case .minutes30: "30 min"
        case .hour1: "1 h"
        case .hours2: "2 h"
        case .whilePluggedIn: "Enchufado"
        case .untilOff: "Sin límite"
        }
    }

    private func format(_ minutes: Int) -> String {
        minutes >= 60 ? "\(minutes / 60) h \(minutes % 60) min" : "\(minutes) min"
    }
}

private struct LidWarningLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            configuration.icon.foregroundStyle(.orange)
            configuration.title.fixedSize(horizontal: false, vertical: true)
        }
    }
}
