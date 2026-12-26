import Foundation

/// El personaje que acompaña en el notch: cuál es, su experiencia y en qué
/// forma va. Sube de nivel con lo que haces en el Mac (100 XP por nivel) y
/// cambia de forma en los niveles de su línea (8 y 20; 12 si solo tiene dos).
///
/// Cada línea guarda su experiencia: si cambias a otra y vuelves, sigue donde
/// estaba. `nil` es la carita, sin personaje.
///
/// Modo «cada hora» (por defecto): a cada hora en punto sale uno al azar de
/// los grupos activados y recorre sus formas dentro de esa hora. Va por el
/// reloj, así que al reabrir Navaja sigue el mismo. Elegir uno en el menú lo
/// apaga.
@MainActor
final class MascotCompanion: ObservableObject {
    enum Event: Equatable {
        case levelUp(Int)
        case evolved(from: Int, to: Int)
    }

    @Published private(set) var line: CharacterLine?
    @Published private(set) var xp = 0
    /// Que se pasee por el notch cuando no suena música.
    @Published var walks: Bool {
        didSet { defaults.set(walks, forKey: Keys.walks) }
    }
    /// Que se pelee con otro de su grupo de vez en cuando.
    @Published var fights: Bool {
        didSet { defaults.set(fights, forKey: Keys.fights) }
    }
    /// Los grupos de los que no sale el de cada hora.
    @Published private(set) var mutedGroups: Set<CharacterGroup> {
        didSet { defaults.set(mutedGroups.map(\.rawValue), forKey: Keys.mutedGroups) }
    }
    /// Un personaje distinto cada hora.
    @Published var rotates: Bool {
        didSet {
            defaults.set(rotates, forKey: Keys.rotates)
            if rotates { applyRotation() } else { restoreChosen() }
        }
    }
    /// La forma de esta hora, en modo «cada hora».
    @Published private(set) var rotationStage = 0

    static let xpPerLevel = 100
    /// Nivel 10 000: por encima, sumar acabaría desbordando el número.
    static let maxXP = 1_000_000
    private let defaults: UserDefaults

    private enum Keys {
        static let line = "mascota.linea"
        static let walks = "mascota.pasea"
        static let fights = "mascota.pelea"
        static let mutedGroups = "mascota.gruposApagados"
        static let rotates = "mascota.cadaHora"
        static func xp(_ line: CharacterLine) -> String { "mascota.xp.\(line.id)" }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        walks = defaults.object(forKey: Keys.walks) as? Bool ?? true
        fights = defaults.object(forKey: Keys.fights) as? Bool ?? true
        mutedGroups = Set((defaults.stringArray(forKey: Keys.mutedGroups) ?? []).compactMap(CharacterGroup.init(rawValue:)))
        rotates = defaults.object(forKey: Keys.rotates) as? Bool ?? true
        if let data = defaults.data(forKey: Keys.line) {
            line = try? JSONDecoder().decode(CharacterLine.self, from: data)
        } else if defaults.string(forKey: Keys.line) == nil {
            line = CharacterCatalog.defaultLine
        }
        xp = line.map(savedXP) ?? 0
        if rotates { applyRotation() }
    }

    private func savedXP(_ line: CharacterLine) -> Int {
        min(max(defaults.integer(forKey: Keys.xp(line)), 0), Self.maxXP)
    }

    var level: Int { 1 + xp / Self.xpPerLevel }
    var stage: Int { rotates ? rotationStage : line?.stage(atLevel: level) ?? 0 }
    var form: SpriteID? { line.map { $0.forms[stage] } }
    var name: String? { line.map { $0.names[stage] } }
    var height: CGFloat { line?.height(stage: stage) ?? 0 }

    /// «Nv. 12 · evoluciona en el Nv. 20» o «Nv. 31 · forma final».
    var progressText: String {
        guard let line else { return "" }
        if rotates {
            let time = Date.FormatStyle(date: .omitted, time: .shortened)
            let hourEnd = Self.hourStart(Date()).addingTimeInterval(3600)
            let next = Self.rotationMinutes(line).dropFirst(rotationStage + 1).first
                .map { "cambia de forma a las \(Self.hourStart(Date()).addingTimeInterval(Double($0) * 60).formatted(time)) · " } ?? ""
            return "\(next)otro personaje a las \(hourEnd.formatted(time))"
        }
        let next = line.evolutionLevels.first { $0 > level }
        let xpInLevel = xp % Self.xpPerLevel
        let tail = next.map { " · cambia de forma en el Nv. \($0)" } ?? (line.forms.count > 1 ? " · forma final" : "")
        return "Nv. \(level) · \(xpInLevel)/\(Self.xpPerLevel) XP\(tail)"
    }

    /// Cambia de personaje. Si es una forma evolucionada (buscada por nombre),
    /// empieza con el nivel de esa forma.
    func choose(_ newLine: CharacterLine?, stage: Int = 0) {
        if rotates { rotates = false }
        line = newLine
        if let newLine {
            defaults.set(try? JSONEncoder().encode(newLine), forKey: Keys.line)
            let minimum = (newLine.evolutionLevels[min(stage, newLine.evolutionLevels.count - 1)] - 1) * Self.xpPerLevel
            xp = max(savedXP(newLine), minimum)
            defaults.set(xp, forKey: Keys.xp(newLine))
        } else {
            defaults.set("cara", forKey: Keys.line)
            xp = 0
        }
    }

    /// Suma experiencia y dice si subió de nivel o evolucionó.
    @discardableResult
    func gain(_ amount: Int) -> Event? {
        guard let line, amount > 0, !rotates else { return nil }
        let (oldLevel, oldStage) = (level, stage)
        xp = min(amount, Self.maxXP - xp) + xp
        defaults.set(xp, forKey: Keys.xp(line))
        if stage != oldStage { return .evolved(from: oldStage, to: stage) }
        return level != oldLevel ? .levelUp(level) : nil
    }

    // MARK: - Cada hora

    enum RotationChange: Equatable {
        case newCharacter
        case evolved(from: Int, to: Int)
    }

    /// Pone el personaje y la forma que tocan ahora y dice qué cambió.
    @discardableResult
    func applyRotation(at date: Date = Date()) -> RotationChange? {
        let (newLine, newStage) = Self.rotation(at: date, among: pool)
        if newLine != line {
            rotationStage = newStage
            line = newLine
            return .newCharacter
        }
        guard newStage != rotationStage else { return nil }
        let old = rotationStage
        rotationStage = newStage
        return .evolved(from: old, to: newStage)
    }

    /// De dónde sale el de cada hora (y los amigos del desfile).
    var pool: [CharacterLine] {
        let lines = CharacterGroup.allCases.filter { !mutedGroups.contains($0) }.flatMap(CharacterCatalog.lines)
        return lines.isEmpty ? CharacterCatalog.featured : lines
    }

    func toggle(_ group: CharacterGroup) {
        mutedGroups.formSymmetricDifference([group])
    }

    /// El próximo momento en que cambia algo: una evolución o la hora siguiente.
    func nextRotationChange(after date: Date = Date()) -> Date {
        let start = Self.hourStart(date)
        let marks = (line.map(Self.rotationMinutes) ?? [0]).map { start.addingTimeInterval(Double($0) * 60) }
        return (marks + [start.addingTimeInterval(3600)]).first { $0 > date } ?? start.addingTimeInterval(3600)
    }

    private func restoreChosen() {
        if let data = defaults.data(forKey: Keys.line) {
            line = try? JSONDecoder().decode(CharacterLine.self, from: data)
        } else {
            line = defaults.string(forKey: Keys.line) == "cara" ? nil : CharacterCatalog.defaultLine
        }
        xp = line.map(savedXP) ?? 0
    }

    static func rotationMinutes(_ line: CharacterLine) -> [Int] {
        switch line.forms.count {
        case 1: [0]
        case 2: [0, 30]
        case 3: [0, 20, 40]
        default: [0, 15, 30, 45]
        }
    }

    /// Quién toca en esa hora: una baraja que se reparte entera, sin repetir,
    /// antes de volver a barajar. Sale del reloj, así que al reabrir la app
    /// sigue el mismo.
    static func rotation(at date: Date, among lines: [CharacterLine]) -> (CharacterLine, Int) {
        let hour = Int(hourStart(date).timeIntervalSince1970 / 3600)
        let (round, position) = hour.quotientAndRemainder(dividingBy: lines.count)
        var deck = deck(round, count: lines.count)
        // Que la baraja nueva no empiece por el último de la anterior.
        if deck.count > 2, deck[0] == Self.deck(round - 1, count: lines.count).last { deck.swapAt(0, 1) }
        let index = deck[position]
        let line = lines[index]
        let minute = Calendar.current.component(.minute, from: date)
        let stage = rotationMinutes(line).lastIndex { minute >= $0 } ?? 0
        return (line, stage)
    }

    private static func deck(_ round: Int, count: Int) -> [Int] {
        var seed = UInt64(bitPattern: Int64(round))
        var deck = Array(0..<count)
        for last in stride(from: count - 1, to: 0, by: -1) {
            // SplitMix64: mismo número, misma baraja.
            seed &+= 0x9E37_79B9_7F4A_7C15
            var x = seed
            x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
            x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
            deck.swapAt(last, Int((x ^ (x >> 31)) % UInt64(last + 1)))
        }
        return deck
    }

    private static func hourStart(_ date: Date) -> Date {
        Calendar.current.dateInterval(of: .hour, for: date)?.start ?? date
    }
}
