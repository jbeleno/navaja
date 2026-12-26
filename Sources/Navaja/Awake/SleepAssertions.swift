import Foundation
import IOKit.pwr_mgt

/// Las dos órdenes a macOS para seguir despierto: no dormir la pantalla por
/// inactividad y no dormir el Mac. La segunda es la que lo mantiene vivo
/// cuando se apaga la pantalla a propósito («Apagar pantalla»).
struct SleepAssertions {
    private var ids: [IOPMAssertionID] = []

    /// Las dos o ninguna.
    mutating func hold() -> Bool {
        release()
        for type in [kIOPMAssertionTypePreventUserIdleDisplaySleep, kIOPMAssertionTypePreventUserIdleSystemSleep] {
            var id = IOPMAssertionID(0)
            guard IOPMAssertionCreateWithName(type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                              "Navaja: mantener despierto" as CFString, &id) == kIOReturnSuccess
            else {
                release()
                return false
            }
            ids.append(id)
        }
        return true
    }

    mutating func release() {
        ids.forEach { IOPMAssertionRelease($0) }
        ids = []
    }
}
