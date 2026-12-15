import XCTest
@testable import KlickCore

final class TapTempoTests: XCTestCase {
    func testSingleTapReturnsNil() {
        var calculator = TapTempoCalculator()
        XCTAssertNil(calculator.tap(at: 10.0))
        XCTAssertEqual(calculator.timestamps, [10.0])
    }

    func testTwoToFourTapsComputeAccurateBPM() {
        var calculator = TapTempoCalculator(maxTaps: 4, timeoutInterval: 2.5)

        // 0.5s intervals = 120 BPM
        XCTAssertNil(calculator.tap(at: 1.0))
        XCTAssertEqual(calculator.tap(at: 1.5), 120)
        XCTAssertEqual(calculator.tap(at: 2.0), 120)
        XCTAssertEqual(calculator.tap(at: 2.5), 120)
    }

    func testAveragesStrictlyLastFourTaps() {
        var calculator = TapTempoCalculator(maxTaps: 4, timeoutInterval: 2.5)

        // First two intervals at 1.0s (60 BPM)
        _ = calculator.tap(at: 0.0)
        XCTAssertEqual(calculator.tap(at: 1.0), 60)

        // Switch to 0.5s intervals (120 BPM) for taps at 1.5, 2.0, 2.5, 3.0
        // Tap 3 (at 1.5): window = [0.0, 1.0, 1.5] -> avg = 0.75s -> 80 BPM
        XCTAssertEqual(calculator.tap(at: 1.5), 80)
        // Tap 4 (at 2.0): window = [0.0, 1.0, 1.5, 2.0] -> avg = 2.0/3 = 0.6667s -> 90 BPM
        XCTAssertEqual(calculator.tap(at: 2.0), 90)
        // Tap 5 (at 2.5): window = [1.0, 1.5, 2.0, 2.5] -> avg = 1.5/3 = 0.5s -> 120 BPM
        XCTAssertEqual(calculator.tap(at: 2.5), 120)
        // Tap 6 (at 3.0): window = [1.5, 2.0, 2.5, 3.0] -> avg = 1.5/3 = 0.5s -> 120 BPM
        XCTAssertEqual(calculator.tap(at: 3.0), 120)
        XCTAssertEqual(calculator.timestamps.count, 4)
    }

    func testTimeoutResetsTapHistory() {
        var calculator = TapTempoCalculator(maxTaps: 4, timeoutInterval: 2.5)

        _ = calculator.tap(at: 1.0)
        XCTAssertEqual(calculator.tap(at: 1.5), 120)

        // Gap > 2.5s resets history and returns nil
        XCTAssertNil(calculator.tap(at: 4.5))
        XCTAssertEqual(calculator.timestamps, [4.5])

        // Next tap at +0.4s (150 BPM) uses only [4.5, 4.9]
        XCTAssertEqual(calculator.tap(at: 4.9), 150)
    }

    func testTapTempoClampsToValidRange() {
        var slowCalc = TapTempoCalculator(maxTaps: 4, timeoutInterval: 3.0)
        _ = slowCalc.tap(at: 0.0)
        // 2.4s interval = 25 BPM -> clamped to 30
        XCTAssertEqual(slowCalc.tap(at: 2.4), 30)

        var fastCalc = TapTempoCalculator(maxTaps: 4, timeoutInterval: 2.5)
        _ = fastCalc.tap(at: 0.0)
        // 0.1s interval = 600 BPM -> clamped to 300
        XCTAssertEqual(fastCalc.tap(at: 0.1), 300)
    }
}
