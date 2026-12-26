import AudioToolbox
import CoreAudio
import Foundation

/// Escucha el audio que sale del Mac y avisa en cada golpe de bajo, para que
/// la mascota baile al ritmo de verdad.
///
/// Usa los «taps» de Core Audio (macOS 14.2+): un dispositivo privado que
/// recibe una copia de lo que suena, sin silenciarlo ni grabarlo. Solo se
/// calcula la energía de los graves y no se guarda nada. La primera vez macOS
/// pide permiso («grabar el audio del sistema»); si se deniega llegan
/// silencios y la mascota baila a un ritmo fijo.
///
/// Solo está encendido mientras suena música en Spotify o Música.
///
/// Se enciende y se apaga desde el hilo principal; con el tap en marcha,
/// `detector` solo lo toca `queue`.
final class BeatTap: @unchecked Sendable {
    /// En la cola principal: un golpe, con su fuerza de 0 a 1.
    var onBeat: (@MainActor (Double) -> Void)?

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private let queue = DispatchQueue(label: "navaja.beat", qos: .userInitiated)
    private var detector = BeatDetector()

    var isRunning: Bool { procID != nil }

    @discardableResult
    func start() -> Bool {
        guard !isRunning, let outputUID = Self.defaultOutputUID() else { return isRunning }
        let description = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        description.uuid = UUID()
        description.isPrivate = true
        description.muteBehavior = .unmuted
        guard AudioHardwareCreateProcessTap(description, &tapID) == noErr else { return false }

        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Navaja ritmo",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true,
                                               kAudioSubTapUIDKey: description.uuid.uuidString]],
        ]
        guard AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID) == noErr else {
            stop()
            return false
        }
        detector = BeatDetector(sampleRate: Self.sampleRate(of: tapID) ?? 48_000)
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, queue) { [weak self] _, input, _, _, _ in
            self?.process(input)
        }
        guard status == noErr, AudioDeviceStart(aggregateID, procID) == noErr else {
            stop()
            return false
        }
        return true
    }

    func stop() {
        if let procID {
            AudioDeviceStop(aggregateID, procID)
            AudioDeviceDestroyIOProcID(aggregateID, procID)
        }
        procID = nil
        if aggregateID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(aggregateID) }
        aggregateID = AudioObjectID(kAudioObjectUnknown)
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        tapID = AudioObjectID(kAudioObjectUnknown)
    }

    deinit { stop() }

    /// En `queue`. El tap entrega Float32; se mezcla a mono sea intercalado o no.
    private func process(_ input: UnsafePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let first = buffers.first, let data = first.mData else { return }
        let channels = Int(max(first.mNumberChannels, 1))
        let frames = Int(first.mDataByteSize) / MemoryLayout<Float>.size / channels
        let samples = data.assumingMemoryBound(to: Float.self)
        var beats: [Double] = []
        for frame in 0..<frames {
            var mono: Float = 0
            for channel in 0..<channels { mono += samples[frame * channels + channel] }
            if buffers.count > 1, let second = buffers[1].mData {
                mono += second.assumingMemoryBound(to: Float.self)[frame]
            }
            if let strength = detector.feed(mono) { beats.append(strength) }
        }
        guard let strength = beats.max() else { return }
        DispatchQueue.main.async { [weak self] in self?.onBeat?(strength) }
    }

    private static func defaultOutputUID() -> String? {
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device) == noErr else { return nil }
        var uid: Unmanaged<CFString>?
        size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        address.mSelector = kAudioDevicePropertyDeviceUID
        guard AudioObjectGetPropertyData(device, &address, 0, nil, &size, &uid) == noErr else { return nil }
        return uid?.takeRetainedValue() as String?
    }

    private static func sampleRate(of tap: AudioObjectID) -> Double? {
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var address = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
                                                 mScope: kAudioObjectPropertyScopeGlobal,
                                                 mElement: kAudioObjectPropertyElementMain)
        guard AudioObjectGetPropertyData(tap, &address, 0, nil, &size, &format) == noErr, format.mSampleRate > 0 else { return nil }
        return format.mSampleRate
    }
}

/// Golpes de bajo por energía: los graves de cada bloque de ~20 ms contra la
/// media del último segundo. Un golpe es un bloque claramente por encima,
/// con al menos 280 ms desde el anterior (más rápido no se baila).
struct BeatDetector {
    private var lowpass: Float = 0
    private var alpha: Float = 0.02
    private var blockEnergy: Float = 0
    private var blockCount = 0
    private var blockSize = 1024
    private var history = [Float](repeating: 0, count: 48)
    private var historyIndex = 0
    private var blocksSinceBeat = 0
    private var minBlocksBetweenBeats = 13

    init(sampleRate: Double = 48_000) {
        // Paso bajo de un polo a ~150 Hz.
        alpha = Float(1 - exp(-2 * Double.pi * 150 / sampleRate))
        blockSize = max(Int(sampleRate * 0.021), 256)
        minBlocksBetweenBeats = Int(0.28 / 0.021)
    }

    mutating func feed(_ sample: Float) -> Double? {
        lowpass += alpha * (sample - lowpass)
        blockEnergy += lowpass * lowpass
        blockCount += 1
        guard blockCount >= blockSize else { return nil }
        let energy = blockEnergy / Float(blockCount)
        blockEnergy = 0
        blockCount = 0
        let average = history.reduce(0, +) / Float(history.count)
        history[historyIndex] = energy
        historyIndex = (historyIndex + 1) % history.count
        blocksSinceBeat += 1
        guard energy > 1e-6, energy > average * 1.45, blocksSinceBeat >= minBlocksBetweenBeats else { return nil }
        blocksSinceBeat = 0
        return Double(min((energy / max(average, 1e-7) - 1.45) / 2, 1))
    }
}
