import KlickCore
import SwiftUI

struct SoundAndSubdivisionView: View {
    @ObservedObject var viewModel: MetronomeViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sound")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Picker(
                    "Sound",
                    selection: Binding(
                        get: { viewModel.soundPreset },
                        set: { viewModel.setSoundPreset($0) }
                    )
                ) {
                    ForEach(SoundPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Subdivision")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Picker(
                    "Subdivision",
                    selection: Binding(
                        get: { viewModel.subdivision },
                        set: { viewModel.setSubdivision($0) }
                    )
                ) {
                    ForEach(Subdivision.allCases) { subdivision in
                        Text(subdivision.shortLabel)
                            .help(subdivision.displayName)
                            .tag(subdivision)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .controlSize(.small)
            }
        }
    }
}
