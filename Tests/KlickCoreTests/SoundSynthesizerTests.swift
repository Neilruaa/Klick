import AVFoundation
import XCTest
@testable import KlickCore

final class SoundSynthesizerTests: XCTestCase {
    func testSynthesizedBuffersAcrossAllPresetsAndRoles() throws {
        let sampleRate = 44_100.0
        // Fastest possible step is 300 BPM 16th note = 0.050s (50 ms)
        let maxAllowedDuration = 0.035

        for preset in SoundPreset.allCases {
            let bank = SoundSynthesizer.makeSoundBank(preset: preset, sampleRate: sampleRate)
            var peaks: [ClickRole: Float] = [:]

            for role in ClickRole.allCases {
                let buffer = bank.buffer(for: role)
                XCTAssertEqual(buffer.format.channelCount, 2)
                XCTAssertEqual(buffer.format.sampleRate, sampleRate, accuracy: 0.1)
                XCTAssertGreaterThan(buffer.frameLength, 0)

                let duration = Double(buffer.frameLength) / sampleRate
                XCTAssertLessThanOrEqual(
                    duration,
                    maxAllowedDuration,
                    "\(preset.displayName) \(role) exceeds 35ms safety bound"
                )

                let channels = try XCTUnwrap(buffer.floatChannelData)
                var maxAbs: Float = 0.0
                for frame in 0..<Int(buffer.frameLength) {
                    let left = channels[0][frame]
                    let right = channels[1][frame]
                    XCTAssertTrue(left.isFinite && right.isFinite)
                    XCTAssertEqual(left, right, accuracy: 1e-6)
                    maxAbs = max(maxAbs, abs(left))
                }
                peaks[role] = maxAbs

                if role == .muted {
                    XCTAssertEqual(maxAbs, 0.0, accuracy: 1e-7)
                } else {
                    XCTAssertGreaterThan(maxAbs, 0.05)
                    XCTAssertLessThanOrEqual(maxAbs, 1.0)
                }
            }

            let accentedPeak = try XCTUnwrap(peaks[.accented])
            let normalPeak = try XCTUnwrap(peaks[.normal])
            let subPeak = try XCTUnwrap(peaks[.subdivision])
            XCTAssertGreaterThan(accentedPeak, normalPeak)
            XCTAssertGreaterThan(normalPeak, subPeak)
        }
    }

    func testBeatStateCyclingAndTimeSignatureResizing() {
        var state = BeatState.accented
        state = state.next
        XCTAssertEqual(state, .normal)
        state = state.next
        XCTAssertEqual(state, .muted)
        state = state.next
        XCTAssertEqual(state, .accented)

        let initial: [BeatState] = [.accented, .muted, .normal, .accented]
        let expanded = TimeSignature.resizedBeatStates(initial, to: 6)
        XCTAssertEqual(expanded, [.accented, .muted, .normal, .accented, .normal, .normal])

        let shrunk = TimeSignature.resizedBeatStates(expanded, to: 3)
        XCTAssertEqual(shrunk, [.accented, .muted, .normal])
    }
}
