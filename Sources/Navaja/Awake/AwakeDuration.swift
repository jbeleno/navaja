import Foundation

extension KeepAwake {
    enum Duration: CaseIterable {
        case minutes30, hour1, hours2, whilePluggedIn, untilOff

        var title: String {
            switch self {
            case .minutes30: "30 minutos"
            case .hour1: "1 hora"
            case .hours2: "2 horas"
            case .whilePluggedIn: "Mientras esté enchufado"
            case .untilOff: "Hasta que lo apague"
            }
        }

        var seconds: TimeInterval? {
            switch self {
            case .minutes30: 30 * 60
            case .hour1: 60 * 60
            case .hours2: 2 * 60 * 60
            case .whilePluggedIn, .untilOff: nil
            }
        }
    }
}
