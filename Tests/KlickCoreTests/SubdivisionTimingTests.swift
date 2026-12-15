import XCTest
@testable import KlickCore

final class SubdivisionTimingTests: XCTestCase {
    func testSubdivisionStepCountsAndSamplePositionsAcrossMeasure() {
        let sampleRate = 48_000.0
        let bpm = 120.0 // 24_000 samples per beat
        let states: [BeatState] = [.accented, .normal, .normal, .normal]

        for subdivision in Subdivision.allCases {
            var clock = SampleClock(
                bpm: bpm,
                subdivision: subdivision,
                sampleRate: sampleRate,
                beatCount: 4
            )

            let expectedStepsInMeasure = 4 * subdivision.stepsPerBeat
            let expectedStepInterval = 24_000.0 / Double(subdivision.stepsPerBeat)

            var steps: [ScheduledStep] = []
            for _ in 0..<expectedStepsInMeasure {
                steps.append(clock.nextStep(beatStates: states))
            }

            XCTAssertEqual(steps.count, expectedStepsInMeasure)

            for (index, step) in steps.enumerated() {
                let expectedSample = Int64((Double(index) * expectedStepInterval).rounded())
                XCTAssertEqual(step.sampleTime, expectedSample)
                XCTAssertEqual(step.beatIndex, index / subdivision.stepsPerBeat)
                XCTAssertEqual(step.subdivisionIndex, index % subdivision.stepsPerBeat)
            }

            // First step of the second measure wraps cleanly back to beat 0, sub 0.
            let measure2Beat1 = clock.nextStep(beatStates: states)
            XCTAssertEqual(measure2Beat1.beatIndex, 0)
            XCTAssertEqual(measure2Beat1.subdivisionIndex, 0)
            XCTAssertEqual(measure2Beat1.sampleTime, 96_000)
        }
    }

    func testSubdivisionVolumeGainReductionAndAccentRoles() {
        XCTAssertLessThan(ClickRole.subdivision.gain, ClickRole.normal.gain)
        XCTAssertLessThan(ClickRole.normal.gain, ClickRole.accented.gain)
        XCTAssertEqual(ClickRole.muted.gain, 0.0)

        let states: [BeatState] = [.accented, .normal, .muted, .normal]
        var clock = SampleClock(bpm: 120, subdivision: .sixteenth, sampleRate: 44_100, beatCount: 4)

        var roles: [ClickRole] = []
        for _ in 0..<(4 * 4) {
            roles.append(clock.nextStep(beatStates: states).role)
        }

        // Beat 1: accented + 3 subdivisions
        XCTAssertEqual(Array(roles[0..<4]), [.accented, .subdivision, .subdivision, .subdivision])
        // Beat 2: normal + 3 subdivisions
        XCTAssertEqual(Array(roles[4..<8]), [.normal, .subdivision, .subdivision, .subdivision])
        // Beat 3 (muted): main beat AND all subdivisions are muted
        XCTAssertEqual(Array(roles[8..<12]), [.muted, .muted, .muted, .muted])
        // Beat 4: normal + 3 subdivisions
        XCTAssertEqual(Array(roles[12..<16]), [.normal, .subdivision, .subdivision, .subdivision])
    }

    func testOddMeterBeatWrapping() {
        let signature = TimeSignature(numerator: 7, denominator: 8)
        let states = TimeSignature.defaultBeatStates(for: signature.numerator)
        var clock = SampleClock(
            bpm: 140,
            subdivision: .eighth,
            sampleRate: 44_100,
            beatCount: signature.numerator
        )

        var beatIndices: [Int] = []
        for _ in 0..<(7 * 2 + 2) {
            let step = clock.nextStep(beatStates: states)
            if step.subdivisionIndex == 0 {
                beatIndices.append(step.beatIndex)
            }
        }

        XCTAssertEqual(beatIndices, [0, 1, 2, 3, 4, 5, 6, 0])
    }
}
