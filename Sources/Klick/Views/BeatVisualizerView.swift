import KlickCore
import SwiftUI

struct BeatVisualizerView: View {
    @ObservedObject var viewModel: MetronomeViewModel

    private var columnsCount: Int {
        let count = viewModel.beatStates.count
        return count > 8 ? (count + 1) / 2 : max(1, count)
    }

    var body: some View {
        VStack(spacing: 6) {
            let indices = Array(viewModel.beatStates.indices)
            let rows: [[Int]] = indices.count > 8
                ? [Array(indices.prefix(columnsCount)), Array(indices.dropFirst(columnsCount))]
                : [indices]

            VStack(spacing: 6) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, rowIndices in
                    HStack(spacing: 5) {
                        ForEach(rowIndices, id: \.self) { index in
                            beatCell(at: index, state: viewModel.beatStates[index])
                        }
                    }
                }
            }
            .animation(.easeOut(duration: 0.08), value: viewModel.tickID)

            HStack {
                Text("Click beat: Accent → Normal → Mute")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Spacer()

                if viewModel.subdivision != .quarter {
                    HStack(spacing: 3) {
                        ForEach(0..<viewModel.subdivision.stepsPerBeat, id: \.self) { subIndex in
                            let isSubActive = viewModel.isPlaying
                                && viewModel.activeBeatIndex != nil
                                && viewModel.activeSubdivisionIndex == subIndex
                            Circle()
                                .fill(isSubActive ? Color.accentColor : Color.primary.opacity(0.18))
                                .frame(width: 5, height: 5)
                        }
                    }
                }
            }
        }
    }

    private func beatCell(at index: Int, state: BeatState) -> some View {
        let isActive = viewModel.isPlaying && viewModel.activeBeatIndex == index
        let isPrimaryPulse = isActive && viewModel.activeSubdivisionIndex == 0

        return Button {
            viewModel.cycleBeatState(at: index)
        } label: {
            VStack(spacing: 3) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(fillColor(for: state, isActive: isActive, isPrimaryPulse: isPrimaryPulse))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(
                                borderColor(for: state, isActive: isActive),
                                style: StrokeStyle(
                                    lineWidth: state == .muted ? 1 : (isActive ? 1.5 : 0.75),
                                    dash: state == .muted ? [3, 2] : []
                                )
                            )
                    )
                    .frame(height: barHeight(for: state))
                    .frame(maxWidth: .infinity)
                    .scaleEffect(y: isPrimaryPulse ? 1.12 : (isActive ? 1.05 : 1.0))

                Text("\(index + 1)")
                    .font(.system(size: 9, weight: isActive ? .bold : .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(isActive ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 38, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Beat \(index + 1), \(state.accessibilityLabel)")
    }

    private func barHeight(for state: BeatState) -> CGFloat {
        switch state {
        case .accented:
            return 24
        case .normal:
            return 18
        case .muted:
            return 12
        }
    }

    private func fillColor(for state: BeatState, isActive: Bool, isPrimaryPulse: Bool) -> Color {
        switch state {
        case .accented:
            if isActive {
                return isPrimaryPulse ? Color.orange : Color.orange.opacity(0.75)
            }
            return Color.orange.opacity(0.32)
        case .normal:
            if isActive {
                return isPrimaryPulse ? Color.accentColor : Color.accentColor.opacity(0.72)
            }
            return Color.primary.opacity(0.14)
        case .muted:
            return isActive ? Color.primary.opacity(0.09) : Color.clear
        }
    }

    private func borderColor(for state: BeatState, isActive: Bool) -> Color {
        switch state {
        case .accented:
            return isActive ? Color.orange : Color.orange.opacity(0.55)
        case .normal:
            return isActive ? Color.accentColor : Color.primary.opacity(0.18)
        case .muted:
            return isActive ? Color.primary.opacity(0.35) : Color.primary.opacity(0.22)
        }
    }
}
