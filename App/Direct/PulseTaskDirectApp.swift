import AppleSiliconTelemetry
import DirectProcessEngine
import SwiftUI
import TaskManagerUI

/// Direct Distribution Edition entry point.
/// Non-sandboxed; links DirectProcessEngine for full Windows Task Manager process & startup control.
@main
struct PulseTaskDirectApp: App {
    @NSApplicationDelegateAdaptor(PulseTaskAppDelegate.self) private var appDelegate
    @State private var store = TelemetryStore(
        capabilities: .directDistribution,
        processProvider: DirectProcessCollector(),
        notifier: SystemAlertNotifier()
    )

    var body: some Scene {
        PulseTaskRootScenes(store: store, appDelegate: appDelegate)
    }
}
