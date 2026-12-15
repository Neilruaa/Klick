import Foundation

public struct TapTempoCalculator: Sendable {
    public let maxTaps: Int
    public let timeoutInterval: TimeInterval
    public private(set) var timestamps: [TimeInterval] = []

    public init(maxTaps: Int = 4, timeoutInterval: TimeInterval = 2.5) {
        self.maxTaps = max(2, maxTaps)
        self.timeoutInterval = max(0.5, timeoutInterval)
    }

    @discardableResult
    public mutating func tap(at timestamp: TimeInterval) -> Int? {
        if let last = timestamps.last {
            let delta = timestamp - last
            if delta > timeoutInterval || delta <= 0 {
                timestamps = [timestamp]
                return nil
            }
        }

        timestamps.append(timestamp)
        if timestamps.count > maxTaps {
            timestamps.removeFirst(timestamps.count - maxTaps)
        }

        guard timestamps.count >= 2,
              let first = timestamps.first,
              let last = timestamps.last
        else {
            return nil
        }

        let intervals = Double(timestamps.count - 1)
        let averageInterval = (last - first) / intervals
        guard averageInterval > 0 else { return nil }

        let rawBPM = (60.0 / averageInterval).rounded()
        return TempoConstants.clampedBPM(Int(rawBPM))
    }

    public mutating func reset() {
        timestamps.removeAll(keepingCapacity: true)
    }
}
