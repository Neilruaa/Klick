import AppKit
import KlickCore
import SwiftUI

struct FooterControlsView: View {
    @ObservedObject var viewModel: MetronomeViewModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    viewModel.toggleMuteVolume()
                } label: {
                    Image(systemName: volumeSymbolName)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                }
                .buttonStyle(.plain)
                .help(viewModel.volume > 0.001 ? "Mute" : "Unmute")

                Slider(
                    value: Binding(
                        get: { viewModel.volume },
                        set: { viewModel.setVolume($0) }
                    ),
                    in: 0...1
                )
                .controlSize(.small)
                .accessibilityLabel("Master Volume")

                Text("\(Int((viewModel.volume * 100).rounded()))%")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .frame(width: 30, alignment: .trailing)
            }

            VStack(alignment: .leading, spacing: 5) {
                Toggle(
                    "Show BPM in menu bar",
                    isOn: $viewModel.showBPMInMenuBar
                )
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .font(.system(size: 11))

                Toggle(
                    "Launch at login",
                    isOn: Binding(
                        get: { viewModel.launchAtLogin },
                        set: { viewModel.setLaunchAtLogin($0) }
                    )
                )
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .font(.system(size: 11))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack {
                Text("Space: Play/Stop · ⌥Click icon")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)

                Spacer()

                Button("Quit") {
                    viewModel.stop()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }

    private var volumeSymbolName: String {
        if viewModel.volume <= 0.001 {
            return "speaker.slash.fill"
        } else if viewModel.volume < 0.35 {
            return "speaker.wave.1.fill"
        } else if viewModel.volume < 0.7 {
            return "speaker.wave.2.fill"
        } else {
            return "speaker.wave.3.fill"
        }
    }
}
