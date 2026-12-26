/// Lo que está pasando en el Mac y el estado que le toca a la mascota.
struct MascotConditions: Equatable {
    var isAsleep = false
    var isMusicPlaying = false
    var isKeptAwake = false
    var isHot = false
    var isTired = false

    /// Si pasan varias cosas a la vez, manda la primera.
    var mood: MascotMood {
        if isAsleep { return .sleeping }
        if isMusicPlaying { return .dancing }
        if isKeptAwake { return .coffee }
        if isHot { return .hot }
        return isTired ? .tired : .happy
    }
}
