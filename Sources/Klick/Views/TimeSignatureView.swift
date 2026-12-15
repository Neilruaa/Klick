import KlickCore
import SwiftUI

struct TimeSignatureView: View {
    @ObservedObject var viewModel: MetronomeViewModel
    @State private var showCustomControls: Bool = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 4)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Time Signature")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                Text(viewModel.timeSignature.displayString)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(0.08))
                    )

                Spacer()

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        showCustomControls.toggle()
                    }
                } label: {
                    HStack(spacing: 3) {
                        Text("Custom")
                        Image(systemName: showCustomControls ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }

            LazyVGrid(columns: columns, spacing: 5) {
                ForEach(TimeSignature.presets) { preset in
                    let isSelected = viewModel.timeSignature == preset
                    Button {
                        viewModel.setTimeSignature(preset)
                    } label: {
                        Text(preset.displayString)
                            .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))
                            .monospacedDigit()
                            .frame(maxWidth: .infinity, minHeight: 22)
                            .foregroundStyle(isSelected ? Color.white : Color.primary)
                            .background(
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.07))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            if showCustomControls || !TimeSignature.presets.contains(viewModel.timeSignature) {
                HStack(spacing: 10) {
                    HStack(spacing: 4) {
                        Text("Beats")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                        Stepper(
                            "\(viewModel.timeSignatureNumerator)",
                            value: Binding(
                                get: { viewModel.timeSignatureNumerator },
                                set: { viewModel.setNumerator($0) }
                            ),
                            in: TimeSignature.minNumerator...TimeSignature.maxNumerator
                        )
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .controlSize(.small)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        Text("Unit")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)

                        Picker(
                            "",
                            selection: Binding(
                                get: { viewModel.timeSignatureDenominator },
                                set: { viewModel.setDenominator($0) }
                            )
                        ) {
                            ForEach(TimeSignature.allowedDenominators, id: \.self) { denom in
                                Text("\(denom)").tag(denom)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .controlSize(.small)
                        .frame(width: 56)
                    }
                }
                .padding(.top, 2)
            }
        }
    }
}
