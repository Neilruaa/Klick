import KlickCore
import SwiftUI

struct MetronomePopoverView: View {
    @ObservedObject var viewModel: MetronomeViewModel

    var body: some View {
        VStack(spacing: 12) {
            TempoControlView(viewModel: viewModel)

            Divider()

            BeatVisualizerView(viewModel: viewModel)

            Divider()

            TimeSignatureView(viewModel: viewModel)

            Divider()

            SoundAndSubdivisionView(viewModel: viewModel)

            Divider()

            FooterControlsView(viewModel: viewModel)
        }
        .padding(14)
        .frame(width: 280)
        .background(.regularMaterial)
    }
}
