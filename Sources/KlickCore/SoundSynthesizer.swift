import AVFoundation
import Foundation

public struct SoundBank {
    public let preset: SoundPreset
    public let sampleRate: Double
    private let buffers: [ClickRole: AVAudioPCMBuffer]

    public init(preset: SoundPreset, sampleRate: Double, buffers: [ClickRole: AVAudioPCMBuffer]) {
        self.preset = preset
        self.sampleRate = sampleRate
        self.buffers = buffers
    }

    public func buffer(for role: ClickRole) -> AVAudioPCMBuffer {
        if let buffer = buffers[role] {
            return buffer
        }
        return SoundSynthesizer.makeSilentBuffer(sampleRate: sampleRate)
    }
}

public enum SoundSynthesizer {
    public static func makeSoundBank(preset: SoundPreset, sampleRate: Double) -> SoundBank {
        var map: [ClickRole: AVAudioPCMBuffer] = [:]
        for role in ClickRole.allCases {
            map[role] = makeBuffer(preset: preset, role: role, sampleRate: sampleRate)
        }
        return SoundBank(preset: preset, sampleRate: sampleRate, buffers: map)
    }

    public static func makeSilentBuffer(sampleRate: Double, frameCount: AVAudioFrameCount = 256) -> AVAudioPCMBuffer {
        let validRate = max(8000.0, sampleRate)
        let format = AVAudioFormat(standardFormatWithSampleRate: validRate, channels: 2)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        if let channels = buffer.floatChannelData {
            for c in 0..<Int(format.channelCount) {
                channels[c].initialize(repeating: 0.0, count: Int(frameCount))
            }
        }
        return buffer
    }

    public static func makeBuffer(
        preset: SoundPreset,
        role: ClickRole,
        sampleRate: Double
    ) -> AVAudioPCMBuffer {
        let validRate = max(8000.0, sampleRate)
        if role == .muted {
            return makeSilentBuffer(sampleRate: validRate)
        }

        let samples: [Float]
        switch preset {
        case .woodblock:
            samples = synthesizeWoodblock(role: role, sampleRate: validRate)
        case .mechanical:
            samples = synthesizeMechanical(role: role, sampleRate: validRate)
        case .digital:
            samples = synthesizeDigital(role: role, sampleRate: validRate)
        }

        let format = AVAudioFormat(standardFormatWithSampleRate: validRate, channels: 2)!
        let frameCount = AVAudioFrameCount(samples.count)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        if let channelData = buffer.floatChannelData {
            for i in 0..<samples.count {
                let sample = samples[i]
                channelData[0][i] = sample
                channelData[1][i] = sample
            }
        }
        return buffer
    }

    private static func synthesizeWoodblock(role: ClickRole, sampleRate: Double) -> [Float] {
        let duration = 0.032
        let frameCount = max(1, Int((duration * sampleRate).rounded()))

        let f1: Double
        let f2: Double
        let tau1: Double
        let tau2: Double
        let transientWeight: Double

        switch role {
        case .accented:
            f1 = 1180.0
            f2 = 1750.0
            tau1 = 0.0055
            tau2 = 0.0030
            transientWeight = 0.30
        case .normal:
            f1 = 880.0
            f2 = 1300.0
            tau1 = 0.0055
            tau2 = 0.0030
            transientWeight = 0.28
        case .subdivision:
            f1 = 1480.0
            f2 = 2190.0
            tau1 = 0.0035
            tau2 = 0.0020
            transientWeight = 0.22
        case .muted:
            return Array(repeating: 0, count: frameCount)
        }

        var rng = DeterministicPRNG(seed: 0x574F_4F44_424C_4B01)
        var raw = [Double](repeating: 0, count: frameCount)
        let attackTime = 0.0004
        let fadeStart = Int(Double(frameCount) * 0.85)

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / attackTime)
            let body1 = sin(2.0 * .pi * f1 * t) * exp(-t / tau1)
            let body2 = 0.35 * sin(2.0 * .pi * f2 * t) * exp(-t / tau2)
            let noise = rng.nextSignedUnit() * exp(-t / 0.0008) * transientWeight
            var value = attack * (body1 + body2 + noise)

            if i >= fadeStart {
                let fadeProgress = Double(i - fadeStart) / Double(max(1, frameCount - fadeStart))
                value *= max(0.0, 1.0 - fadeProgress)
            }
            raw[i] = value
        }

        return normalizeAndScale(raw, targetPeak: 0.92 * Double(role.gain))
    }

    private static func synthesizeMechanical(role: ClickRole, sampleRate: Double) -> [Float] {
        let duration = 0.018
        let frameCount = max(1, Int((duration * sampleRate).rounded()))

        let f1: Double
        let f2: Double
        let tau1: Double
        let tau2: Double
        let transientScale: Double

        switch role {
        case .accented:
            f1 = 2200.0
            f2 = 4100.0
            tau1 = 0.0025
            tau2 = 0.0015
            transientScale = 0.85
        case .normal:
            f1 = 1550.0
            f2 = 3100.0
            tau1 = 0.0028
            tau2 = 0.0016
            transientScale = 0.78
        case .subdivision:
            f1 = 2800.0
            f2 = 4600.0
            tau1 = 0.0018
            tau2 = 0.0011
            transientScale = 0.60
        case .muted:
            return Array(repeating: 0, count: frameCount)
        }

        var rng = DeterministicPRNG(seed: 0x4D45_4348_5449_434B)
        var raw = [Double](repeating: 0, count: frameCount)
        let attackTime = 0.00015
        let fadeStart = Int(Double(frameCount) * 0.82)
        var prevNoise = 0.0

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / attackTime)
            let white = rng.nextSignedUnit()
            let highPassed = white - 0.6 * prevNoise
            prevNoise = white

            let transient = transientScale * highPassed * exp(-t / 0.0007)
            let ring1 = sin(2.0 * .pi * f1 * t) * exp(-t / tau1)
            let ring2 = 0.45 * sin(2.0 * .pi * f2 * t) * exp(-t / tau2)
            var value = attack * (transient + 0.65 * (ring1 + ring2))

            if i >= fadeStart {
                let fadeProgress = Double(i - fadeStart) / Double(max(1, frameCount - fadeStart))
                value *= max(0.0, 1.0 - fadeProgress)
            }
            raw[i] = value
        }

        return normalizeAndScale(raw, targetPeak: 0.94 * Double(role.gain))
    }

    private static func synthesizeDigital(role: ClickRole, sampleRate: Double) -> [Float] {
        let duration = 0.028
        let frameCount = max(1, Int((duration * sampleRate).rounded()))

        let frequency: Double
        switch role {
        case .accented:
            frequency = 1760.0 // A6
        case .normal:
            frequency = 1046.5 // C6
        case .subdivision:
            frequency = 1318.5 // E6
        case .muted:
            return Array(repeating: 0, count: frameCount)
        }

        var raw = [Double](repeating: 0, count: frameCount)
        let attackTime = 0.001
        let tau = 0.0065
        let fadeStart = Int(Double(frameCount) * 0.85)

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / attackTime)
            let phase = (t * frequency).truncatingRemainder(dividingBy: 1.0)
            let sine = sin(2.0 * .pi * frequency * t)
            let triangle = 1.0 - 4.0 * abs(phase - 0.5)
            let waveform = 0.7 * sine + 0.3 * triangle
            var value = attack * waveform * exp(-t / tau)

            if i >= fadeStart {
                let fadeProgress = Double(i - fadeStart) / Double(max(1, frameCount - fadeStart))
                value *= max(0.0, 1.0 - fadeProgress)
            }
            raw[i] = value
        }

        return normalizeAndScale(raw, targetPeak: 0.90 * Double(role.gain))
    }

    private static func normalizeAndScale(_ samples: [Double], targetPeak: Double) -> [Float] {
        let peak = samples.reduce(0.0) { max($0, abs($1)) }
        guard peak > 0 else {
            return Array(repeating: 0.0, count: samples.count)
        }
        let scale = targetPeak / peak
        return samples.map { Float($0 * scale) }
    }
}

private struct DeterministicPRNG {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func nextSignedUnit() -> Double {
        let unit = Double(nextUInt64() >> 11) / Double(1 << 53)
        return unit * 2.0 - 1.0
    }
}
