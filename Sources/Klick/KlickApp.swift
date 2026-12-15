import AppKit
import KlickCore
import SwiftUI

@main
struct KlickApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = MetronomeViewModel()

    var body: some Scene {
        MenuBarExtra {
            MetronomePopoverView(viewModel: viewModel)
                .onAppear {
                    wireQuickToggle()
                }
        } label: {
            MenuBarLabelView(viewModel: viewModel)
                .onAppear {
                    wireQuickToggle()
                }
        }
        .menuBarExtraStyle(.window)
    }

    private func wireQuickToggle() {
        appDelegate.onQuickToggle = { [weak viewModel] in
            Task { @MainActor in
                viewModel?.togglePlayback()
            }
        }
    }
}

private struct MenuBarLabelView: View {
    @ObservedObject var viewModel: MetronomeViewModel

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: viewModel.isPlaying ? "metronome.fill" : "metronome")
                .imageScale(.medium)

            if viewModel.isPlaying && viewModel.showBPMInMenuBar {
                Text("\(viewModel.bpm)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .accessibilityLabel("Klick Metronome")
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var onQuickToggle: (() -> Void)?
    private var eventMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .rightMouseUp]
        ) { [weak self] event in
            guard let self, self.isStatusBarEvent(event) else {
                return event
            }

            switch event.type {
            case .rightMouseDown:
                self.onQuickToggle?()
                return nil
            case .rightMouseUp:
                return nil
            case .leftMouseDown where event.modifierFlags.contains(.option):
                self.onQuickToggle?()
                return nil
            default:
                return event
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
    }

    private func isStatusBarEvent(_ event: NSEvent) -> Bool {
        guard let window = event.window else { return false }
        let className = String(describing: type(of: window))
        return className.contains("StatusBar") || window.level == .statusBar
    }
}
