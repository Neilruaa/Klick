import AppKit
import KlickCore
import SwiftUI

struct TempoControlView: View {
    @ObservedObject var viewModel: MetronomeViewModel

    @State private var isEditingBPM: Bool = false
    @State private var bpmInputText: String = ""
    @State private var tapHighlighted: Bool = false
    @FocusState private var isBPMFieldFocused: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                stepButton(systemName: "minus", delta: -1, helpText: "Decrease BPM (Option-click for -5)")

                Spacer(minLength: 4)

                bpmReadout

                Spacer(minLength: 4)

                stepButton(systemName: "plus", delta: 1, helpText: "Increase BPM (Option-click for +5)")
            }

            Slider(
                value: Binding(
                    get: { Double(viewModel.bpm) },
                    set: { viewModel.setBPM(Int($0.rounded())) }
                ),
                in: Double(TempoConstants.minBPM)...Double(TempoConstants.maxBPM),
                step: 1
            )
            .controlSize(.small)
            .accessibilityLabel("Tempo BPM")

            HStack(spacing: 8) {
                playStopButton

                Button {
                    viewModel.tapTempo()
                    triggerTapFlash()
                } label: {
                    Text("Tap")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 58, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(tapHighlighted ? Color.accentColor.opacity(0.28) : Color.primary.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(
                                    tapHighlighted ? Color.accentColor.opacity(0.7) : Color.primary.opacity(0.12),
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .help("Tap tempo (averages last 4 taps)")
            }
        }
    }

    @ViewBuilder
    private var bpmReadout: some View {
        VStack(spacing: 0) {
            if isEditingBPM {
                TextField("", text: $bpmInputText)
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.plain)
                    .frame(width: 96)
                    .focused($isBPMFieldFocused)
                    .onSubmit {
                        commitBPMEdit()
                    }
                    .onChange(of: isBPMFieldFocused) { focused in
                        if !focused && isEditingBPM {
                            commitBPMEdit()
                        }
                    }
                    .onExitCommand {
                        isEditingBPM = false
                        isBPMFieldFocused = false
                    }
            } else {
                Button {
                    bpmInputText = "\(viewModel.bpm)"
                    isEditingBPM = true
                    DispatchQueue.main.async {
                        isBPMFieldFocused = true
                    }
                } label: {
                    Text("\(viewModel.bpm)")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .frame(minWidth: 84)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Click to enter BPM (30–300)")
            }

            Text("BPM")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.0)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var playStopButton: some View {
        let baseButton = Button {
            if isEditingBPM {
                commitBPMEdit()
            }
            viewModel.togglePlayback()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: viewModel.isPlaying ? "stop.fill" : "play.fill")
                    .font(.system(size: 11, weight: .bold))
                Text(viewModel.isPlaying ? "Stop" : "Start")
                    .font(.system(size: 12, weight: .semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 28)
            .foregroundStyle(Color.white)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(viewModel.isPlaying ? Color.red.opacity(0.88) : Color.accentColor)
            )
        }
        .buttonStyle(.plain)
        .help("Play / Stop (Space)")

        if isEditingBPM {
            baseButton
        } else {
            baseButton.keyboardShortcut(.space, modifiers: [])
        }
    }

    private func stepButton(systemName: String, delta: Int, helpText: String) -> some View {
        Button {
            let optionHeld = NSApp.currentEvent?.modifierFlags.contains(.option) ?? false
            viewModel.incrementBPM(by: optionHeld ? delta * 5 : delta)
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(Color.primary.opacity(0.08))
                )
                .overlay(
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
    }

    private func commitBPMEdit() {
        let digitsOnly = bpmInputText.trimmingCharacters(in: .whitespacesAndNewlines)
        if let parsed = Int(digitsOnly) {
            viewModel.setBPM(parsed)
        }
        isEditingBPM = false
        isBPMFieldFocused = false
    }

    private func triggerTapFlash() {
        withAnimation(.easeOut(duration: 0.08)) {
            tapHighlighted = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.easeOut(duration: 0.15)) {
                tapHighlighted = false
            }
        }
    }
}
