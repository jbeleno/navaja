/// Contraseñas aleatorias de 20 caracteres sin los que se confunden (0/O, 1/l/I).
enum PasswordGenerator {
    private static let letters = Array("abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ")
    private static let digits = Array("23456789")
    private static let symbols = Array("!@#$%&*-_+=?")

    static func make(length: Int = 20) -> String {
        let all = letters + digits + symbols
        var characters = [letters.randomElement()!, digits.randomElement()!, symbols.randomElement()!]
        characters += (0..<(length - characters.count)).map { _ in all.randomElement()! }
        return String(characters.shuffled())
    }
}
