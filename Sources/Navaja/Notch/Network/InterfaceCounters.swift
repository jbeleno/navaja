import Darwin

/// Bytes recibidos y enviados por una interfaz de red desde que arrancó
/// el Mac, leídos del kernel con `sysctl net.link.generic.ifdata.<n>.general`
/// (contadores de 64 bits, los mismos que enseña `netstat -ib`).
/// La otra vía habitual, NET_RT_IFLIST2, a las apps normales les da los
/// contadores recortados a 32 bits: vuelven a cero cada 4 GB.
enum InterfaceCounters {
    struct Bytes: Equatable {
        var received: UInt64
        var sent: UInt64

        static func - (lhs: Bytes, rhs: Bytes) -> Bytes {
            // Si el contador se reinició (interfaz nueva), se cuenta desde cero.
            Bytes(received: lhs.received - min(rhs.received, lhs.received),
                  sent: lhs.sent - min(rhs.sent, lhs.sent))
        }

        var total: UInt64 { received + sent }
    }

    // Constantes de <net/if_mib.h>, que Swift no importa.
    private static let netlinkGeneric: Int32 = 0
    private static let ifmibIfdata: Int32 = 2
    private static let ifdataGeneral: Int32 = 1

    static func read(interface: String) -> Bytes? {
        let index = Int32(if_nametoindex(interface))
        guard index > 0 else { return nil }
        var mib: [Int32] = [CTL_NET, PF_LINK, netlinkGeneric, ifmibIfdata, index, ifdataGeneral]
        var data = ifmibdata()
        var length = MemoryLayout<ifmibdata>.size
        guard sysctl(&mib, UInt32(mib.count), &data, &length, nil, 0) == 0 else { return nil }
        return Bytes(received: data.ifmd_data.ifi_ibytes, sent: data.ifmd_data.ifi_obytes)
    }
}
