import Foundation

/// Un recordatorio escrito de corrido: «llamar al banco mañana a las 9:30».
/// La fecha se busca al principio y al final, nunca en medio, y lo que no se
/// entiende como fecha se queda en el título: nada de lo escrito se pierde.
struct ReminderPhrase: Equatable {
    let title: String
    let due: Due

    struct Due: Equatable {
        let date: Date
        /// Sin hora dicha es para todo el día.
        let hasTime: Bool
    }

    /// Sin fecha, para hoy: es lo que enseña la pestaña. Devuelve nil si no queda título.
    init?(_ text: String, now: Date = Date(), calendar: Calendar = .current) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        let parser = WhenParser(words: words, now: now, calendar: calendar)
        let found = parser.atTheEnd() ?? parser.atTheStart()
        let rest = found.map { found in words.indices.filter { !found.range.contains($0) }.map { words[$0] } } ?? words
        let title = rest.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,.;:-"))
        guard !title.isEmpty else { return nil }
        self.title = title
        due = found?.due ?? Due(date: calendar.startOfDay(for: now), hasTime: false)
    }

    /// «hoy», «mañana, 9:30», «lunes 4 ene, 18:00».
    func dueText(now: Date = Date(), calendar: Calendar = .current) -> String {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: due.date)).day ?? 0
        let day = switch days {
        case 0: "hoy"
        case 1: "mañana"
        default: due.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
        }
        return due.hasTime ? "\(day), \(due.date.formatted(date: .omitted, time: .shortened))" : day
    }
}

/// Las formas de decir cuándo que se entienden: hoy, mañana, pasado mañana, un
/// día de la semana, «el 4 de enero», «4/1», «en 20 minutos», «dentro de 2 días»,
/// «esta noche» y una hora («a las 9», «9:30», «5 pm», «a las 8 de la noche»,
/// «por la tarde»), solas o día y hora, con o sin «para» delante.
private struct WhenParser {
    typealias Found = (due: ReminderPhrase.Due, range: Range<Int>)

    private let words: [String]
    private let now: Date
    private let calendar: Calendar

    private static let weekdays = ["domingo", "lunes", "martes", "miercoles", "jueves", "viernes", "sabado"]
    private static let months = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
    /// Detrás de estas no empieza una fecha: «el libro de los lunes», «pan de hoy».
    private static let notBefore: Set<String> = ["de", "del", "la", "los", "las", "esta", "toda", "cada", "por", "para", "un", "una", "y"]

    private enum PartOfDay: String {
        case morning = "manana", afternoon = "tarde", night = "noche"

        /// La de «por la mañana», «esta tarde»… cuando no se dice otra.
        var usualHour: Int {
            switch self {
            case .morning: 9
            case .afternoon: 16
            case .night: 20
            }
        }

        /// «Las 5 de la tarde» en horas del día. Desde las 24 es la madrugada siguiente: «las 12 de la noche».
        func hour(_ said: Int) -> Int {
            guard said <= 12 else { return said }
            switch self {
            case .morning: return said
            case .afternoon: return said % 12 + 12
            case .night: return said < 6 || said == 12 ? said % 12 + 24 : said + 12
            }
        }
    }

    init(words: [String], now: Date, calendar: Calendar) {
        self.words = words.map {
            $0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).trimmingCharacters(in: CharacterSet(charactersIn: ",.;"))
        }
        self.now = now
        self.calendar = calendar
    }

    func atTheEnd() -> Found? {
        for start in words.indices where start == 0 || !Self.notBefore.contains(words[start - 1]) {
            if let (due, end) = when(from: start), end == words.count { return (due, start..<end) }
        }
        return nil
    }

    func atTheStart() -> Found? {
        when(from: 0).map { ($0.due, 0..<$0.end) }
    }

    // MARK: - Día y hora

    private struct Time {
        /// De 24 en adelante, ya es del día siguiente.
        let hour: Int
        let minute: Int
        /// Sin «de la tarde» ni «pm», «a las 5» puede ser cualquiera de las dos.
        let isExact: Bool
    }

    private func when(from start: Int) -> (due: ReminderPhrase.Due, end: Int)? {
        if word(start) == "para" { return when(from: start + 1) }
        if let found = after(from: start) ?? laterToday(from: start) { return found }
        if let (day, end) = day(from: start) {
            guard let (time, last) = time(from: end) else { return (.init(date: day, hasTime: false), end) }
            return at(time, on: day).map { (.init(date: $0, hasTime: true), last) }
        }
        if let (time, end) = time(from: start) {
            if let (day, last) = day(from: end) { return at(time, on: day).map { (.init(date: $0, hasTime: true), last) } }
            return next(time).map { (.init(date: $0, hasTime: true), end) }
        }
        return nil
    }

    /// «en 20 minutos», «dentro de 3 días».
    private func after(from start: Int) -> (due: ReminderPhrase.Due, end: Int)? {
        var index = start
        if word(index) == "dentro", word(index + 1) == "de" { index += 2 } else if word(index) == "en" { index += 1 } else { return nil }
        guard let first = word(index) else { return nil }
        if first == "media", word(index + 1) == "hora" { return (.init(date: now.addingTimeInterval(30 * 60), hasTime: true), index + 2) }
        // «2 h» y «2h».
        let digits = String(first.prefix(while: \.isNumber))
        let isTogether = !digits.isEmpty && digits != first
        let unit = isTogether ? String(first.dropFirst(digits.count)) : word(index + 1)
        let end = index + (isTogether ? 1 : 2)
        guard let amount = ["un", "una"].contains(first) ? 1 : Int(digits), (1...999).contains(amount) else { return nil }
        let today = calendar.startOfDay(for: now)
        switch unit {
        case "minuto", "minutos", "min": return (.init(date: now.addingTimeInterval(Double(amount) * 60), hasTime: true), end)
        case "hora", "horas", "h": return (.init(date: now.addingTimeInterval(Double(amount) * 3600), hasTime: true), end)
        case "dia", "dias": return calendar.date(byAdding: .day, value: amount, to: today).map { (.init(date: $0, hasTime: false), end) }
        case "semana", "semanas": return calendar.date(byAdding: .day, value: amount * 7, to: today).map { (.init(date: $0, hasTime: false), end) }
        default: return nil
        }
    }

    /// «esta noche», «esta tarde a las 5». Si ya ha pasado no se entiende como fecha.
    private func laterToday(from start: Int) -> (due: ReminderPhrase.Due, end: Int)? {
        guard word(start) == "esta", let part = part(at: start + 1), part != .morning else { return nil }
        let (time, end) = time(in: part, from: start + 2)
        guard let date = date(time.hour, time.minute, on: now), date > now else { return nil }
        return (.init(date: date, hasTime: true), end)
    }

    private func part(at index: Int) -> PartOfDay? {
        word(index).flatMap(PartOfDay.init)
    }

    /// Lo que sigue a «por la tarde»: «a las 5» o nada.
    private func time(in part: PartOfDay, from start: Int) -> (Time, Int) {
        guard let (time, end) = time(from: start) else { return (Time(hour: part.usualHour, minute: 0, isExact: true), start) }
        return (Time(hour: part.hour(time.hour), minute: time.minute, isExact: true), end)
    }

    private func day(from start: Int) -> (Date, Int)? {
        let today = calendar.startOfDay(for: now)
        func inDays(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: today) ?? today }
        switch word(start) {
        case "hoy": return (today, start + 1)
        case "manana": return (inDays(1), start + 1)
        case "pasado" where word(start + 1) == "manana": return (inDays(2), start + 2)
        default: break
        }
        var index = start
        while let next = word(index), ["el", "este", "proximo"].contains(next) { index += 1 }
        guard let name = word(index) else { return nil }
        if let weekday = Self.weekdays.firstIndex(of: name) {
            // El lunes dicho en lunes es el que viene.
            let ahead = (weekday + 1 - calendar.component(.weekday, from: now) + 7) % 7
            return (inDays(ahead == 0 ? 7 : ahead), index + 1)
        }
        if let number = Int(name), word(index + 1) == "de", let month = word(index + 2).flatMap(Self.months.firstIndex(of:)) {
            return nextDay(number, month: month + 1).map { ($0, index + 3) }
        }
        // «24/7», y «1/2 libra de queso»: con «el» delante sí es un día.
        if index == start, name == "24/7" || (start == 0 && ["1/2", "1/3", "2/3", "1/4", "3/4"].contains(name)) { return nil }
        let parts = name.split(separator: "/", omittingEmptySubsequences: false).map { Int($0) }
        if parts.count == 2, let number = parts[0], let month = parts[1] {
            return nextDay(number, month: month).map { ($0, index + 1) }
        }
        return nil
    }

    /// Este año o, si ya pasó, el que viene. nil si ese día no existe.
    private func nextDay(_ day: Int, month: Int) -> Date? {
        let year = calendar.component(.year, from: now)
        for candidate in [year, year + 1] {
            let components = DateComponents(year: candidate, month: month, day: day)
            guard components.isValidDate(in: calendar), let date = calendar.date(from: components) else { continue }
            if date >= calendar.startOfDay(for: now) { return date }
        }
        return nil
    }

    private func time(from start: Int) -> (Time, Int)? {
        if word(start) == "al", word(start + 1) == "mediodia" { return (Time(hour: 12, minute: 0, isExact: true), start + 2) }
        if word(start) == "por", word(start + 1) == "la", let part = part(at: start + 2) { return time(in: part, from: start + 3) }
        var index = start
        let hasPreposition = word(start) == "a" && ["la", "las"].contains(word(start + 1) ?? "")
        if hasPreposition { index += 2 }
        guard var text = word(index) else { return nil }
        index += 1
        var suffix: String?
        for ending in ["am", "pm", "h"] where text.hasSuffix(ending) && text.count > ending.count {
            text.removeLast(ending.count)
            suffix = ending
        }
        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map { Int($0) }
        guard (1...2).contains(parts.count), var hour = parts[0], (0...23).contains(hour) else { return nil }
        guard let minute = parts.count == 2 ? parts[1] : 0, (0...59).contains(minute) else { return nil }
        if suffix == nil, let next = word(index), ["am", "pm", "h"].contains(next) {
            suffix = next
            index += 1
        }
        if suffix == nil, ["de", "por"].contains(word(index)), word(index + 1) == "la", let part = part(at: index + 2) {
            return (Time(hour: part.hour(hour), minute: minute, isExact: true), index + 3)
        }
        // Un número suelto no es una hora («comprar 3»). «A 9h» lo es; «estudiar 2h» es lo que dura.
        guard hasPreposition || parts.count == 2 || (suffix != nil && (suffix != "h" || hour > 6)) else { return nil }
        if suffix == "pm", hour < 12 { hour += 12 }
        if suffix == "am", hour == 12 { hour = 0 }
        return (Time(hour: hour, minute: minute, isExact: suffix != nil || hour > 12 || hour == 0), index)
    }

    /// La próxima vez que el reloj marque esa hora.
    private func next(_ time: Time) -> Date? {
        let today = calendar.startOfDay(for: now)
        let hours = time.isExact ? [time.hour % 24, time.hour] : [time.hour, (time.hour + 12) % 24].sorted()
        for hour in hours {
            if let date = date(hour, time.minute, on: today), date > now { return date }
        }
        return calendar.date(byAdding: .day, value: 1, to: today).flatMap { at(time, on: $0) }
    }

    /// En un día concreto, sin más pistas, de 7 a 12 es por la mañana y de 1 a 6 por la tarde.
    private func at(_ time: Time, on day: Date) -> Date? {
        if calendar.isDate(day, inSameDayAs: now), !time.isExact, let date = next(time), calendar.isDate(date, inSameDayAs: now) { return date }
        let hour = !time.isExact && time.hour < 7 ? time.hour + 12 : time.hour
        return date(hour, time.minute, on: day)
    }

    private func date(_ hour: Int, _ minute: Int, on day: Date) -> Date? {
        calendar.date(byAdding: .day, value: hour / 24, to: day)
            .flatMap { calendar.date(bySettingHour: hour % 24, minute: minute, second: 0, of: $0) }
    }

    private func word(_ index: Int) -> String? {
        words.indices.contains(index) ? words[index] : nil
    }
}
