import XCTest
@testable import Navaja

final class ReminderPhraseTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Bogota")!
        return calendar
    }()

    /// Miércoles 23 de diciembre de 2026, 15:10.
    private var now: Date { date(2026, 12, 23, 15, 10) }

    private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func check(_ text: String, _ title: String, _ due: Date, hasTime: Bool, line: UInt = #line) {
        let phrase = ReminderPhrase(text, now: now, calendar: calendar)
        XCTAssertEqual(phrase?.title, title, text, line: line)
        XCTAssertEqual(phrase?.due, .init(date: due, hasTime: hasTime), text, line: line)
    }

    func testWithoutADateItIsForToday() {
        check("Comprar café", "Comprar café", date(2026, 12, 23), hasTime: false)
        check("  comprar   3 panes ", "comprar 3 panes", date(2026, 12, 23), hasTime: false)
        XCTAssertNil(ReminderPhrase("   ", now: now, calendar: calendar))
        XCTAssertNil(ReminderPhrase("mañana a las 9", now: now, calendar: calendar))
    }

    func testDayAndTimeAtEitherEnd() {
        check("llamar al banco mañana a las 9:30", "llamar al banco", date(2026, 12, 24, 9, 30), hasTime: true)
        check("Mañana 9:30, llamar al banco", "llamar al banco", date(2026, 12, 24, 9, 30), hasTime: true)
        check("dentista a las 11 el lunes", "dentista", date(2026, 12, 28, 11), hasTime: true)
        check("pagar la luz pasado mañana", "pagar la luz", date(2026, 12, 25), hasTime: false)
        check("reunión el miércoles", "reunión", date(2026, 12, 30), hasTime: false)
        check("cumple de Ana el 4 de enero", "cumple de Ana", date(2027, 1, 4), hasTime: false)
        // Los ejemplos de la guía y del propio campo.
        check("llamar al banco mañana 9:30", "llamar al banco", date(2026, 12, 24, 9, 30), hasTime: true)
        check("el viernes reunión", "reunión", date(2026, 12, 25), hasTime: false)
        check("dentista 4 de enero", "dentista", date(2027, 1, 4), hasTime: false)
        check("sacar la ropa en 20 minutos", "sacar la ropa", date(2026, 12, 23, 15, 30), hasTime: true)
        check("renovar el pase 31/12 a las 10 am", "renovar el pase", date(2026, 12, 31, 10), hasTime: true)
    }

    func testHoursWithoutMorningOrEveningAreTheNextOnes() {
        check("salir a las 4", "salir", date(2026, 12, 23, 16), hasTime: true)
        check("salir a las 3", "salir", date(2026, 12, 24, 15), hasTime: true)
        check("salir a las 9", "salir", date(2026, 12, 23, 21), hasTime: true)
        check("salir a las 9 de la mañana", "salir", date(2026, 12, 24, 9), hasTime: true)
        check("salir mañana a las 5", "salir", date(2026, 12, 24, 17), hasTime: true)
        check("salir mañana a las 5 am", "salir", date(2026, 12, 24, 5), hasTime: true)
        check("salir 18:45", "salir", date(2026, 12, 23, 18, 45), hasTime: true)
        check("medicina 12 am", "medicina", date(2026, 12, 24), hasTime: true)
        check("comer mañana al mediodía", "comer", date(2026, 12, 24, 12), hasTime: true)
    }

    func testFromNow() {
        check("sacar el pan en 20 minutos", "sacar el pan", date(2026, 12, 23, 15, 30), hasTime: true)
        check("sacar el pan en media hora", "sacar el pan", date(2026, 12, 23, 15, 40), hasTime: true)
        check("dentro de 2 h llamar", "llamar", date(2026, 12, 23, 17, 10), hasTime: true)
        check("sacar la ropa en 2h", "sacar la ropa", date(2026, 12, 23, 17, 10), hasTime: true)
        check("sacar el pan en 20min", "sacar el pan", date(2026, 12, 23, 15, 30), hasTime: true)
        check("revisar el riego dentro de 10 días", "revisar el riego", date(2027, 1, 2), hasTime: false)
    }

    func testAsPeopleSayIt() {
        check("comprar pan para mañana", "comprar pan", date(2026, 12, 24), hasTime: false)
        check("para el viernes, entregar el informe", "entregar el informe", date(2026, 12, 25), hasTime: false)
        check("sacar la basura esta noche", "sacar la basura", date(2026, 12, 23, 20), hasTime: true)
        check("regar las plantas mañana por la tarde", "regar las plantas", date(2026, 12, 24, 16), hasTime: true)
        check("regar las plantas por la mañana", "regar las plantas", date(2026, 12, 24, 9), hasTime: true)
        check("llamar el lunes por la mañana", "llamar", date(2026, 12, 28, 9), hasTime: true)
        check("cena esta noche a las 9", "cena", date(2026, 12, 23, 21), hasTime: true)
        check("bajar la basura esta noche a las 12", "bajar la basura", date(2026, 12, 24), hasTime: true)
        check("llamar mañana a las 8 por la noche", "llamar", date(2026, 12, 24, 20), hasTime: true)
        check("reunión mañana por la tarde a las 5", "reunión", date(2026, 12, 24, 17), hasTime: true)
        check("reunión mañana por la mañana a las 9", "reunión", date(2026, 12, 24, 9), hasTime: true)
        check("cena el lunes por la noche a las 9", "cena", date(2026, 12, 28, 21), hasTime: true)
        check("medicina a las 12 de la noche", "medicina", date(2026, 12, 24), hasTime: true)
        check("brindis el 31/12 a las 12 de la noche", "brindis", date(2027, 1, 1), hasTime: true)
        check("medicina a las 12 de la mañana", "medicina", date(2026, 12, 24, 12), hasTime: true)
        // Ya son las 15:10: esta mañana no puede avisar.
        check("esta mañana regar", "esta mañana regar", date(2026, 12, 23), hasTime: false)
    }

    /// Lo que parece fecha pero es parte de la frase se queda en el título.
    func testWhatIsNotADateStaysInTheTitle() {
        for text in ["leer el libro de los lunes", "comprar pan de hoy", "ver capítulo 9", "llegar a la oficina", "mirar en 3 sitios", "ocupar toda la mañana", "regalo para 2",
                     "comprar mañana y noche, el perfume", "arreglar 99:99", "ir el 31/2", "el informe",
                     "estudiar 2h", "estudiar 2 h", "1/2 libra de queso", "soporte 24/7"] {
            check(text, text, date(2026, 12, 23), hasTime: false)
        }
    }

    func testTheSameWordsWithADayAreADate() {
        check("reunión 18h", "reunión", date(2026, 12, 23, 18), hasTime: true)
        check("dentista mañana 9h", "dentista", date(2026, 12, 24, 9), hasTime: true)
        check("el 1/2 renovar el seguro", "renovar el seguro", date(2027, 2, 1), hasTime: false)
        check("dentista 9h mañana", "dentista", date(2026, 12, 24, 9), hasTime: true)
        check("estudiar 2h el lunes", "estudiar 2h", date(2026, 12, 28), hasTime: false)
        check("mañana 2h de estudio", "2h de estudio", date(2026, 12, 24), hasTime: false)
        check("mañana por la tarde 2 h de estudio", "2 h de estudio", date(2026, 12, 24, 16), hasTime: true)
    }

    /// El día que cambia la hora, «esta noche» sigue siendo a las 20:00.
    func testTonightOnTheDayTheClocksChange() throws {
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Madrid"))
        let morning = date(2026, 10, 25, 10)
        XCTAssertEqual(ReminderPhrase("cena esta noche", now: morning, calendar: calendar)?.due.date, date(2026, 10, 25, 20))
    }

    func testSaysTheDayAsYouWould() {
        func due(_ text: String) -> String? { ReminderPhrase(text, now: now, calendar: calendar)?.dueText(now: now, calendar: calendar) }
        XCTAssertEqual(due("x"), "hoy")
        XCTAssertEqual(due("x mañana"), "mañana")
        XCTAssertEqual(due("x el lunes")?.contains("28"), true)
    }
}
