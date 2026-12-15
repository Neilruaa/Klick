import XCTest
@testable import KlickCore

final class TimingMathTests: XCTestCase {
    func testExactSamplesPerBeatAtStandardSampleRates() {
        XCTAssertEqual(
            MetronomeTiming.exactSamplesPerBeat(bpm: 60, sampleRate: 44_100),
            44_100.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            MetronomeTiming.exactSamplesPerBeat(bpm: 120, sampleRate: 44_100),
            22_050.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            MetronomeTiming.exactSamplesPerBeat(bpm: 120, sampleRate: 48_000),
            24_000.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            MetronomeTiming.exactSamplesPerBeat(bpm: 30, sampleRate: 48_000),
            96_000.0,
            accuracy: 1e-9
        )
        XCTAssertEqual(
            MetronomeTiming.exactSamplesPerBeat(bpm: 300, sampleRate: 48_000),
            9_600.0,
            accuracy: 1e-9
        )
    }

    func testBPMClampingBounds() {
        XCTAssertEqual(TempoConstants.clampedBPM(10), 30)
        XCTAssertEqual(TempoConstants.clampedBPM(30), 30)
        XCTAssertEqual(TempoConstants.clampedBPM(127), 127)
        XCTAssertEqual(TempoConstants.clampedBPM(300), 300)
        XCTAssertEqual(TempoConstants.clampedBPM(450), 300)
    }

    func testZeroDriftOverTenThousandStepsAtFractionalSampleTempo() {
        let bpm = 127.0
        let sampleRate = 44_100.0
        let subdivision = Subdivision.sixteenth
        let states: [BeatState] = [.accented, .normal, .normal, .normal]

        var clock = SampleClock(
            bpm: bpm,
            subdivision: subdivision,
            sampleRate: sampleRate,
            beatCount: 4
        )

        let totalSteps = 10_000
        var lastSampleTime: Int64 = -1

        for _ in 0..<totalSteps {
            let step = clock.nextStep(beatStates: states)
            XCTAssertGreaterThan(step.sampleTime, lastSampleTime)
            lastSampleTime = step.sampleTime
        }

        let nextStep = clock.nextStep(beatStates: states)
        let exactExpected = Double(totalSteps) * (60.0 / bpm) * sampleRate / Double(subdivision.stepsPerBeat)
        let errorSamples = abs(Double(nextStep.sampleTime) - exactExpected)

        XCTAssertLessThanOrEqual(
            errorSamples,
            0.5,
            "Sample clock drifted by \(errorSamples) samples over \(totalSteps) steps"
        )
    }

    func testMidStreamTempoChangeReanchorsWithoutBackwardsJump() {
        let states = TimeSignature.defaultBeatStates(for: 4)
        var clock = SampleClock(bpm: 120, subdivision: .quarter, sampleRate: 48_000, beatCount: 4)

        let step0 = clock.nextStep(beatStates: states)
        let step1 = clock.nextStep(beatStates: states)
        XCTAssertEqual(step0.sampleTime, 0)
        XCTAssertEqual(step1.sampleTime, 24_000)

        // Next expected sample before tempo change is 48_000.
        clock.updateTempo(bpm: 240) // 12_000 samples/beat at 48 kHz
        let step2 = clock.nextStep(beatStates: states)
        let step3 = clock.nextStep(beatStates: states)

        XCTAssertEqual(step2.sampleTime, 48_000)
        XCTAssertEqual(step3.sampleTime, 60_000)
        XCTAssertEqual(step2.beatIndex, 2)
        XCTAssertEqual(step3.beatIndex, 3)
    }
}
