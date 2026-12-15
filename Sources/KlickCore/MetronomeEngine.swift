import AVFoundation
import Foundation

public struct BeatEvent: Sendable, Equatable {
    public let beatIndex: Int
    public let subdivisionIndex: Int
    public let role: ClickRole
    public let tickID: UInt64

    public init(beatIndex: Int, subdivisionIndex: Int, role: ClickRole, tickID: UInt64) {
        self.beatIndex = beatIndex
        self.subdivisionIndex = subdivisionIndex
        self.role = role
        self.tickID = tickID
    }
}

public final class MetronomeEngine {
    public var onBeat: ((BeatEvent) -> Void)?

    private let schedulingQueue = DispatchQueue(
        label: "com.klick.metronome.scheduler",
        qos: .userInteractive
    )

    private let audioEngine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()

    private var sampleRate: Double = 44100.0
    private var soundBanks: [SoundPreset: SoundBank] = [:]
    private var sampleClock: SampleClock
    private var beatStates: [BeatState]
    private var soundPreset: SoundPreset
    private var volume: Float

    private var isRunning: Bool = false
    private var generation: UInt64 = 0
    private var inFlightCount: Int = 0
    private var tickCounter: UInt64 = 0
    private var configObserver: NSObjectProtocol?

    private let minLookaheadBuffers = 2
    private let maxLookaheadBuffers = 6
    private let lookaheadWindowSeconds = 0.15

    public init(
        bpm: Int = TempoConstants.defaultBPM,
        timeSignature: TimeSignature = TimeSignature(numerator: 4, denominator: 4),
        beatStates: [BeatState]? = nil,
        subdivision: Subdivision = .quarter,
        soundPreset: SoundPreset = .woodblock,
        volume: Float = 0.85
    ) {
        let initialStates = TimeSignature.resizedBeatStates(
            beatStates ?? TimeSignature.defaultBeatStates(for: timeSignature.numerator),
            to: timeSignature.numerator
        )
        self.beatStates = initialStates
        self.soundPreset = soundPreset
        self.volume = min(max(volume, 0.0), 1.0)
        self.sampleClock = SampleClock(
            bpm: Double(TempoConstants.clampedBPM(bpm)),
            subdivision: subdivision,
            sampleRate: 44100.0,
            beatCount: timeSignature.numerator
        )

        audioEngine.attach(playerNode)
        configureAudioGraphLocked()
        installConfigurationObserver()
    }

    deinit {
        if let observer = configObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        playerNode.stop()
        audioEngine.stop()
    }

    public func start() {
        schedulingQueue.async { [weak self] in
            self?.startLocked()
        }
    }

    public func stop() {
        schedulingQueue.async { [weak self] in
            self?.stopLocked()
        }
    }

    public func updateBPM(_ bpm: Int) {
        let clamped = TempoConstants.clampedBPM(bpm)
        schedulingQueue.async { [weak self] in
            self?.sampleClock.updateTempo(bpm: Double(clamped))
        }
    }

    public func updateTimeSignature(_ timeSignature: TimeSignature, beatStates: [BeatState]) {
        let normalized = TimeSignature.resizedBeatStates(beatStates, to: timeSignature.numerator)
        schedulingQueue.async { [weak self] in
            guard let self else { return }
            self.beatStates = normalized
            self.sampleClock.updateBeatCount(timeSignature.numerator)
        }
    }

    public func updateBeatStates(_ states: [BeatState]) {
        schedulingQueue.async { [weak self] in
            guard let self else { return }
            self.beatStates = TimeSignature.resizedBeatStates(states, to: self.sampleClock.beatCount)
        }
    }

    public func updateSubdivision(_ subdivision: Subdivision) {
        schedulingQueue.async { [weak self] in
            self?.sampleClock.updateSubdivision(subdivision)
        }
    }

    public func updateSoundPreset(_ preset: SoundPreset) {
        schedulingQueue.async { [weak self] in
            self?.soundPreset = preset
        }
    }

    public func updateVolume(_ volume: Float) {
        let clamped = min(max(volume, 0.0), 1.0)
        schedulingQueue.async { [weak self] in
            guard let self else { return }
            self.volume = clamped
            self.playerNode.volume = clamped
        }
    }

    // MARK: - Private Audio Graph & Scheduling

    private func installConfigurationObserver() {
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: audioEngine,
            queue: nil
        ) { [weak self] _ in
            self?.schedulingQueue.async {
                self?.handleConfigurationChangeLocked()
            }
        }
    }

    private func handleConfigurationChangeLocked() {
        let wasRunning = isRunning
        if wasRunning {
            generation &+= 1
            playerNode.stop()
            audioEngine.stop()
            isRunning = false
            inFlightCount = 0
        }

        configureAudioGraphLocked()

        if wasRunning {
            startLocked()
        }
    }

    private func configureAudioGraphLocked() {
        let hardwareRate = audioEngine.outputNode.outputFormat(forBus: 0).sampleRate
        let resolvedRate = hardwareRate > 0 ? hardwareRate : 44100.0
        let rateChanged = abs(resolvedRate - sampleRate) > 0.5 || soundBanks.isEmpty

        sampleRate = resolvedRate
        sampleClock.updateSampleRate(resolvedRate)

        let stereoFormat = AVAudioFormat(standardFormatWithSampleRate: resolvedRate, channels: 2)!
        audioEngine.disconnectNodeOutput(playerNode)
        audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: stereoFormat)

        if rateChanged {
            var rebuilt: [SoundPreset: SoundBank] = [:]
            for preset in SoundPreset.allCases {
                rebuilt[preset] = SoundSynthesizer.makeSoundBank(preset: preset, sampleRate: resolvedRate)
            }
            soundBanks = rebuilt
        }
    }

    private func startLocked() {
        guard !isRunning else { return }

        let latestHardwareRate = audioEngine.outputNode.outputFormat(forBus: 0).sampleRate
        if latestHardwareRate > 0 && abs(latestHardwareRate - sampleRate) > 0.5 {
            configureAudioGraphLocked()
        }

        generation &+= 1
        let activeGeneration = generation
        inFlightCount = 0
        sampleClock.reset(anchorSampleTime: 0)
        playerNode.volume = volume

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            return
        }

        isRunning = true
        scheduleLookaheadLocked(generation: activeGeneration)
        playerNode.play()
    }

    private func stopLocked() {
        generation &+= 1
        isRunning = false
        inFlightCount = 0
        playerNode.stop()
        audioEngine.stop()
    }

    private func scheduleLookaheadLocked(generation activeGeneration: UInt64) {
        guard isRunning, generation == activeGeneration else { return }

        let currentPlayerSample = currentPlayerSampleTimeLocked()
        let lookaheadSamples = Int64((lookaheadWindowSeconds * sampleRate).rounded())

        while inFlightCount < maxLookaheadBuffers {
            let nextSample = sampleClock.peekNextSampleTime()
            let needMinimum = inFlightCount < minLookaheadBuffers
            let withinWindow = (nextSample - currentPlayerSample) < lookaheadSamples
            guard needMinimum || withinWindow else { break }

            // Recover gracefully if system sleep or CPU stall caused the clock to fall behind hardware render time.
            if let playerSample = currentPlayerSampleIfValidLocked(),
               sampleClock.peekNextSampleTime() < playerSample {
                let catchupMargin = Int64((0.05 * sampleRate).rounded())
                sampleClock.reanchor(to: playerSample + catchupMargin)
            }

            let step = sampleClock.nextStep(beatStates: beatStates)
            let buffer = bufferForStepLocked(role: step.role)
            let when = AVAudioTime(sampleTime: step.sampleTime, atRate: sampleRate)

            inFlightCount += 1
            playerNode.scheduleBuffer(
                buffer,
                at: when,
                options: [],
                completionCallbackType: .dataConsumed
            ) { [weak self] _ in
                self?.schedulingQueue.async {
                    self?.handleBufferConsumedLocked(
                        step: step,
                        capturedGeneration: activeGeneration
                    )
                }
            }
        }
    }

    private func handleBufferConsumedLocked(step: ScheduledStep, capturedGeneration: UInt64) {
        guard generation == capturedGeneration, isRunning else { return }

        inFlightCount = max(0, inFlightCount - 1)
        tickCounter &+= 1
        let event = BeatEvent(
            beatIndex: step.beatIndex,
            subdivisionIndex: step.subdivisionIndex,
            role: step.role,
            tickID: tickCounter
        )

        DispatchQueue.main.async { [weak self] in
            self?.onBeat?(event)
        }

        scheduleLookaheadLocked(generation: capturedGeneration)
    }

    private func bufferForStepLocked(role: ClickRole) -> AVAudioPCMBuffer {
        if let bank = soundBanks[soundPreset] {
            return bank.buffer(for: role)
        }
        return SoundSynthesizer.makeBuffer(preset: soundPreset, role: role, sampleRate: sampleRate)
    }

    private func currentPlayerSampleTimeLocked() -> Int64 {
        currentPlayerSampleIfValidLocked() ?? 0
    }

    private func currentPlayerSampleIfValidLocked() -> Int64? {
        guard isRunning,
              let nodeTime = playerNode.lastRenderTime,
              nodeTime.isSampleTimeValid,
              let playerTime = playerNode.playerTime(forNodeTime: nodeTime)
        else {
            return nil
        }
        return playerTime.sampleTime
    }
}
