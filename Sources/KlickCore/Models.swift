import Foundation

public enum TempoConstants {
    public static let minBPM: Int = 30
    public static let maxBPM: Int = 300
    public static let defaultBPM: Int = 120

    public static func clampedBPM(_ value: Int) -> Int {
        min(max(value, minBPM), maxBPM)
    }

    public static func clampedBPM(_ value: Double) -> Double {
        min(max(value, Double(minBPM)), Double(maxBPM))
    }
}

public enum BeatState: String, CaseIterable, Codable, Sendable {
    case accented
    case normal
    case muted

    public var next: BeatState {
        switch self {
        case .accented:
            return .normal
        case .normal:
            return .muted
        case .muted:
            return .accented
        }
    }

    public var accessibilityLabel: String {
        switch self {
        case .accented:
            return "Accented"
        case .normal:
            return "Normal"
        case .muted:
            return "Muted"
        }
    }
}

public enum Subdivision: Int, CaseIterable, Codable, Sendable, Identifiable {
    case quarter = 1
    case eighth = 2
    case triplet = 3
    case sixteenth = 4

    public var id: Int { rawValue }

    public var stepsPerBeat: Int { rawValue }

    public var displayName: String {
        switch self {
        case .quarter:
            return "Quarter"
        case .eighth:
            return "Eighth"
        case .triplet:
            return "Triplet"
        case .sixteenth:
            return "Sixteenth"
        }
    }

    public var shortLabel: String {
        switch self {
        case .quarter:
            return "1/4"
        case .eighth:
            return "1/8"
        case .triplet:
            return "1/8\u{2083}"
        case .sixteenth:
            return "1/16"
        }
    }
}

public enum SoundPreset: String, CaseIterable, Codable, Sendable, Identifiable {
    case woodblock
    case mechanical
    case digital

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .woodblock:
            return "Woodblock"
        case .mechanical:
            return "Mechanical"
        case .digital:
            return "Digital"
        }
    }
}

public struct TimeSignature: Equatable, Hashable, Codable, Sendable, Identifiable {
    public let numerator: Int
    public let denominator: Int

    public static let minNumerator: Int = 1
    public static let maxNumerator: Int = 16
    public static let allowedDenominators: [Int] = [2, 4, 8, 16]

    public static let presets: [TimeSignature] = [
        TimeSignature(numerator: 2, denominator: 4),
        TimeSignature(numerator: 3, denominator: 4),
        TimeSignature(numerator: 4, denominator: 4),
        TimeSignature(numerator: 5, denominator: 4),
        TimeSignature(numerator: 6, denominator: 8),
        TimeSignature(numerator: 7, denominator: 8),
        TimeSignature(numerator: 9, denominator: 8),
        TimeSignature(numerator: 12, denominator: 8)
    ]

    public var id: String { displayString }

    public var displayString: String {
        "\(numerator)/\(denominator)"
    }

    public init(numerator: Int, denominator: Int) {
        self.numerator = min(max(numerator, Self.minNumerator), Self.maxNumerator)
        if Self.allowedDenominators.contains(denominator) {
            self.denominator = denominator
        } else {
            self.denominator = 4
        }
    }

    public static func defaultBeatStates(for numerator: Int) -> [BeatState] {
        let count = min(max(numerator, minNumerator), maxNumerator)
        guard count > 0 else { return [.accented] }
        var states = Array(repeating: BeatState.normal, count: count)
        states[0] = .accented
        return states
    }

    public static func resizedBeatStates(_ existing: [BeatState], to count: Int) -> [BeatState] {
        let clampedCount = min(max(count, minNumerator), maxNumerator)
        if existing.isEmpty {
            return defaultBeatStates(for: clampedCount)
        }
        if existing.count >= clampedCount {
            return Array(existing.prefix(clampedCount))
        }
        return existing + Array(repeating: BeatState.normal, count: clampedCount - existing.count)
    }
}

public enum ClickRole: Equatable, Hashable, CaseIterable, Sendable {
    case accented
    case normal
    case subdivision
    case muted

    public var gain: Float {
        switch self {
        case .accented:
            return 1.0
        case .normal:
            return 0.78
        case .subdivision:
            return 0.42
        case .muted:
            return 0.0
        }
    }

    public static func role(beatState: BeatState, subdivisionIndex: Int) -> ClickRole {
        if beatState == .muted {
            return .muted
        }
        if subdivisionIndex > 0 {
            return .subdivision
        }
        return beatState == .accented ? .accented : .normal
    }
}
