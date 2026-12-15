import Combine
import Foundation
import SwiftUI

@MainActor
public final class MetronomeViewModel: ObservableObject {
    @AppStorage("klick.bpm") public var bpm: Int = TempoConstants.defaultBPM
    @AppStorage("klick.ts.numerator") public var timeSignatureNumerator: Int = 4
    @AppStorage("klick.ts.denominator") public var timeSignatureDenominator: Int = 4
    @AppStorage("klick.subdivision") private var subdivisionRawValue: Int = Subdivision.quarter.rawValue
    @AppStorage("klick.soundPreset") private var soundPresetRawValue: String = SoundPreset.woodblock.rawValue
    @AppStorage("klick.volume") public var volume: Double = 0.85
    @AppStorage("klick.beatStates") private var beatStatesEncoded: String = ""
    @AppStorage("klick.showBPMInMenuBar") public var showBPMInMenuBar: Bool = true

    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var activeBeatIndex: Int? = nil
    @Published public private(set) var activeSubdivisionIndex: Int = 0
    @Published public private(set) var tickID: UInt64 = 0
    @Published public private(set) var beatStates: [BeatState] = TimeSignature.defaultBeatStates(for: 4)
    @Published public private(set) var tapFlashID: UInt64 = 0
    @Published public var launchAtLogin: Bool = false

    public var timeSignature: TimeSignature {
        TimeSignature(numerator: timeSignatureNumerator, denominator: timeSignatureDenominator)
    }

    public var subdivision: Subdivision {
        Subdivision(rawValue: subdivisionRawValue) ?? .quarter
    }

    public var soundPreset: SoundPreset {
        SoundPreset(rawValue: soundPresetRawValue) ?? .woodblock
    }

    private let engine: MetronomeEngine
    private let launchAtLoginManager = LaunchAtLoginManager()
    private var tapTempoCalculator = TapTempoCalculator(maxTaps: 4, timeoutInterval: 2.5)
    private var lastNonZeroVolume: Double = 0.85

    public init() {
        let initialBPM = TempoConstants.clampedBPM(
            UserDefaults.standard.object(forKey: "klick.bpm") as? Int ?? TempoConstants.defaultBPM
        )
        let initialNumerator = UserDefaults.standard.object(forKey: "klick.ts.numerator") as? Int ?? 4
        let initialDenominator = UserDefaults.standard.object(forKey: "klick.ts.denominator") as? Int ?? 4
        let initialTS = TimeSignature(numerator: initialNumerator, denominator: initialDenominator)
        let initialSub = Subdivision(
            rawValue: UserDefaults.standard.object(forKey: "klick.subdivision") as? Int ?? Subdivision.quarter.rawValue
        ) ?? .quarter
        let initialPreset = SoundPreset(
            rawValue: UserDefaults.standard.string(forKey: "klick.soundPreset") ?? SoundPreset.woodblock.rawValue
        ) ?? .woodblock
        let initialVolume = UserDefaults.standard.object(forKey: "klick.volume") as? Double ?? 0.85
        let encodedStates = UserDefaults.standard.string(forKey: "klick.beatStates") ?? ""
        let parsedStates = Self.decodeBeatStates(encodedStates, numerator: initialTS.numerator)

        self.engine = MetronomeEngine(
            bpm: initialBPM,
            timeSignature: initialTS,
            beatStates: parsedStates,
            subdivision: initialSub,
            soundPreset: initialPreset,
            volume: Float(initialVolume)
        )

        self.bpm = initialBPM
        self.timeSignatureNumerator = initialTS.numerator
        self.timeSignatureDenominator = initialTS.denominator
        self.beatStates = parsedStates
        if initialVolume > 0.01 {
            self.lastNonZeroVolume = initialVolume
        }
        self.launchAtLogin = launchAtLoginManager.isEnabled

        engine.onBeat = { [weak self] event in
            guard let self, self.isPlaying else { return }
            self.activeBeatIndex = event.beatIndex
            self.activeSubdivisionIndex = event.subdivisionIndex
            self.tickID = event.tickID
        }
    }

    public func togglePlayback() {
        if isPlaying {
            stop()
        } else {
            start()
        }
    }

    public func start() {
        guard !isPlaying else { return }
        isPlaying = true
        activeBeatIndex = nil
        activeSubdivisionIndex = 0
        engine.start()
    }

    public func stop() {
        guard isPlaying else { return }
        isPlaying = false
        activeBeatIndex = nil
        activeSubdivisionIndex = 0
        engine.stop()
    }

    public func setBPM(_ value: Int) {
        let clamped = TempoConstants.clampedBPM(value)
        if bpm != clamped {
            bpm = clamped
        }
        engine.updateBPM(clamped)
    }

    public func incrementBPM(by delta: Int) {
        setBPM(bpm + delta)
    }

    public func tapTempo() {
        tapFlashID &+= 1
        if let calculatedBPM = tapTempoCalculator.tap(at: ProcessInfo.processInfo.systemUptime) {
            setBPM(calculatedBPM)
        }
    }

    public func setTimeSignature(_ signature: TimeSignature) {
        let isSameNumerator = timeSignatureNumerator == signature.numerator
        timeSignatureNumerator = signature.numerator
        timeSignatureDenominator = signature.denominator

        let updatedStates: [BeatState]
        if isSameNumerator {
            updatedStates = TimeSignature.resizedBeatStates(beatStates, to: signature.numerator)
        } else {
            updatedStates = TimeSignature.defaultBeatStates(for: signature.numerator)
        }

        beatStates = updatedStates
        beatStatesEncoded = Self.encodeBeatStates(updatedStates)
        engine.updateTimeSignature(signature, beatStates: updatedStates)
    }

    public func setNumerator(_ numerator: Int) {
        let updatedTS = TimeSignature(numerator: numerator, denominator: timeSignatureDenominator)
        timeSignatureNumerator = updatedTS.numerator
        let updatedStates = TimeSignature.resizedBeatStates(beatStates, to: updatedTS.numerator)
        beatStates = updatedStates
        beatStatesEncoded = Self.encodeBeatStates(updatedStates)
        engine.updateTimeSignature(updatedTS, beatStates: updatedStates)
    }

    public func setDenominator(_ denominator: Int) {
        let updatedTS = TimeSignature(numerator: timeSignatureNumerator, denominator: denominator)
        timeSignatureDenominator = updatedTS.denominator
        engine.updateTimeSignature(updatedTS, beatStates: beatStates)
    }

    public func cycleBeatState(at index: Int) {
        guard beatStates.indices.contains(index) else { return }
        var updated = beatStates
        updated[index] = updated[index].next
        beatStates = updated
        beatStatesEncoded = Self.encodeBeatStates(updated)
        engine.updateBeatStates(updated)
    }

    public func setSubdivision(_ subdivision: Subdivision) {
        subdivisionRawValue = subdivision.rawValue
        engine.updateSubdivision(subdivision)
    }

    public func setSoundPreset(_ preset: SoundPreset) {
        soundPresetRawValue = preset.rawValue
        engine.updateSoundPreset(preset)
    }

    public func setVolume(_ value: Double) {
        let clamped = min(max(value, 0.0), 1.0)
        volume = clamped
        if clamped > 0.01 {
            lastNonZeroVolume = clamped
        }
        engine.updateVolume(Float(clamped))
    }

    public func toggleMuteVolume() {
        if volume > 0.001 {
            lastNonZeroVolume = volume
            setVolume(0.0)
        } else {
            setVolume(lastNonZeroVolume > 0.01 ? lastNonZeroVolume : 0.85)
        }
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLogin = launchAtLoginManager.setEnabled(enabled)
    }

    private static func encodeBeatStates(_ states: [BeatState]) -> String {
        states.map(\.rawValue).joined(separator: ",")
    }

    private static func decodeBeatStates(_ encoded: String, numerator: Int) -> [BeatState] {
        guard !encoded.isEmpty else {
            return TimeSignature.defaultBeatStates(for: numerator)
        }
        let parsed = encoded.split(separator: ",").compactMap { BeatState(rawValue: String($0)) }
        return TimeSignature.resizedBeatStates(parsed, to: numerator)
    }
}
