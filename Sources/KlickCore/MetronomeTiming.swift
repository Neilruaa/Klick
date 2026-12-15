import Foundation

public struct MetronomeTiming: Sendable {
    public static func secondsPerBeat(bpm: Double) -> Double {
        let clamped = TempoConstants.clampedBPM(bpm)
        return 60.0 / clamped
    }

    public static func exactSamplesPerBeat(bpm: Double, sampleRate: Double) -> Double {
        secondsPerBeat(bpm: bpm) * sampleRate
    }

    public static func exactSamplesPerSubdivision(
        bpm: Double,
        subdivision: Subdivision,
        sampleRate: Double
    ) -> Double {
        exactSamplesPerBeat(bpm: bpm, sampleRate: sampleRate) / Double(subdivision.stepsPerBeat)
    }

    public static func samplePosition(
        anchorSample: Int64,
        stepIndex: Int64,
        bpm: Double,
        subdivision: Subdivision,
        sampleRate: Double
    ) -> Int64 {
        let stepSamples = exactSamplesPerSubdivision(
            bpm: bpm,
            subdivision: subdivision,
            sampleRate: sampleRate
        )
        let offset = Int64((Double(stepIndex) * stepSamples).rounded())
        return anchorSample + offset
    }
}

public struct ScheduledStep: Equatable, Sendable {
    public let sampleTime: Int64
    public let beatIndex: Int
    public let subdivisionIndex: Int
    public let role: ClickRole

    public init(sampleTime: Int64, beatIndex: Int, subdivisionIndex: Int, role: ClickRole) {
        self.sampleTime = sampleTime
        self.beatIndex = beatIndex
        self.subdivisionIndex = subdivisionIndex
        self.role = role
    }
}

public struct SampleClock: Sendable {
    public private(set) var anchorSampleTime: Int64
    public private(set) var stepIndexSinceAnchor: Int64
    public private(set) var bpm: Double
    public private(set) var subdivision: Subdivision
    public private(set) var sampleRate: Double
    public private(set) var beatCount: Int
    public private(set) var currentBeatIndex: Int
    public private(set) var currentSubdivisionIndex: Int

    public init(
        bpm: Double = Double(TempoConstants.defaultBPM),
        subdivision: Subdivision = .quarter,
        sampleRate: Double = 44100.0,
        beatCount: Int = 4,
        anchorSampleTime: Int64 = 0
    ) {
        self.anchorSampleTime = anchorSampleTime
        self.stepIndexSinceAnchor = 0
        self.bpm = TempoConstants.clampedBPM(bpm)
        self.subdivision = subdivision
        self.sampleRate = max(8000.0, sampleRate)
        self.beatCount = max(1, beatCount)
        self.currentBeatIndex = 0
        self.currentSubdivisionIndex = 0
    }

    public mutating func reset(anchorSampleTime: Int64 = 0) {
        self.anchorSampleTime = anchorSampleTime
        self.stepIndexSinceAnchor = 0
        self.currentBeatIndex = 0
        self.currentSubdivisionIndex = 0
    }

    public func peekNextSampleTime() -> Int64 {
        MetronomeTiming.samplePosition(
            anchorSample: anchorSampleTime,
            stepIndex: stepIndexSinceAnchor,
            bpm: bpm,
            subdivision: subdivision,
            sampleRate: sampleRate
        )
    }

    public mutating func nextStep(beatStates: [BeatState]) -> ScheduledStep {
        let sampleTime = peekNextSampleTime()
        let beatIndex = currentBeatIndex % max(1, beatCount)
        let subIndex = currentSubdivisionIndex % subdivision.stepsPerBeat
        let beatState: BeatState = beatIndex < beatStates.count ? beatStates[beatIndex] : .normal
        let role = ClickRole.role(beatState: beatState, subdivisionIndex: subIndex)

        let step = ScheduledStep(
            sampleTime: sampleTime,
            beatIndex: beatIndex,
            subdivisionIndex: subIndex,
            role: role
        )

        stepIndexSinceAnchor += 1
        currentSubdivisionIndex += 1
        if currentSubdivisionIndex >= subdivision.stepsPerBeat {
            currentSubdivisionIndex = 0
            currentBeatIndex = (currentBeatIndex + 1) % max(1, beatCount)
        }

        return step
    }

    public mutating func updateTempo(bpm: Double) {
        let clamped = TempoConstants.clampedBPM(bpm)
        guard abs(clamped - self.bpm) > .ulpOfOne else { return }
        let nextSample = peekNextSampleTime()
        self.anchorSampleTime = nextSample
        self.stepIndexSinceAnchor = 0
        self.bpm = clamped
    }

    public mutating func updateSubdivision(_ newSubdivision: Subdivision) {
        guard newSubdivision != self.subdivision else { return }
        let nextSample = peekNextSampleTime()
        self.anchorSampleTime = nextSample
        self.stepIndexSinceAnchor = 0
        self.subdivision = newSubdivision
        if currentSubdivisionIndex >= newSubdivision.stepsPerBeat {
            currentSubdivisionIndex = newSubdivision.stepsPerBeat - 1
        }
    }

    public mutating func updateBeatCount(_ count: Int) {
        self.beatCount = max(1, count)
        self.currentBeatIndex = self.currentBeatIndex % self.beatCount
    }

    public mutating func updateSampleRate(_ newSampleRate: Double) {
        let validRate = max(8000.0, newSampleRate)
        self.sampleRate = validRate
    }

    public mutating func reanchor(to sampleTime: Int64) {
        self.anchorSampleTime = sampleTime
        self.stepIndexSinceAnchor = 0
    }
}
